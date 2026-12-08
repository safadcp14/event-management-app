from django.core.mail import send_mail
from django.db import transaction
from django.utils import timezone
from rest_framework import generics, permissions, status
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from marketplace.models import AvailabilityBlock, Listing
from .models import Booking
from .serializers import BookingCancellationSerializer, BookingDecisionSerializer, BookingSerializer


class CustomerBookingListCreateView(generics.ListCreateAPIView):
    serializer_class = BookingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return Booking.objects.filter(customer=self.request.user).select_related("listing", "customer", "cancelled_by")

    def perform_create(self, serializer):
        if self.request.user.role != "customer":
            raise PermissionDenied("Only customer accounts can request bookings.")
        serializer.save(customer=self.request.user)


class ManagerBookingListView(generics.ListAPIView):
    serializer_class = BookingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if self.request.user.role != "manager":
            return Booking.objects.none()
        queryset = Booking.objects.filter(listing__manager=self.request.user).select_related("listing", "customer", "cancelled_by")
        booking_status = self.request.query_params.get("status")
        if booking_status in Booking.Status.values:
            queryset = queryset.filter(status=booking_status)
        return queryset


class BookingDecisionView(APIView):
    permission_classes = [permissions.IsAuthenticated]

    def post(self, request, pk):
        if request.user.role != "manager":
            raise PermissionDenied("Only event managers can respond to booking requests.")
        serializer = BookingDecisionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        decision = serializer.validated_data["decision"]
        response_text = serializer.validated_data.get("response", "")
        now = timezone.now()

        with transaction.atomic():
            # Lock the listing row so simultaneous approvals for the same listing are serialized.
            booking = (
                Booking.objects.select_related("customer")
                .select_for_update()
                .filter(pk=pk, listing__manager=request.user)
                .first()
            )
            if booking is None:
                return Response({"detail": "Booking request not found."}, status=status.HTTP_404_NOT_FOUND)
            listing = Listing.objects.select_for_update().get(pk=booking.listing_id)
            if booking.status != Booking.Status.PENDING:
                return Response({"detail": "Only pending requests can be decided."}, status=status.HTTP_409_CONFLICT)

            if decision == "accept":
                overlapping = Booking.objects.filter(
                    listing=listing,
                    status=Booking.Status.CONFIRMED,
                    start_at__lt=booking.end_at,
                    end_at__gt=booking.start_at,
                ).exists()
                block_exists = AvailabilityBlock.objects.filter(
                    listing=listing,
                    start_date__lte=timezone.localtime(booking.end_at).date(),
                    end_date__gte=timezone.localtime(booking.start_at).date(),
                ).exists()
                if overlapping or block_exists:
                    return Response(
                        {"detail": "This request conflicts with a confirmed booking or manager-blocked date."},
                        status=status.HTTP_409_CONFLICT,
                    )
                booking.status = Booking.Status.CONFIRMED
            else:
                booking.status = Booking.Status.DECLINED

            booking.manager_response = response_text
            booking.save(update_fields=["status", "manager_response", "updated_at"])

        # Email delivery is best-effort; the booking decision remains committed if the mail provider is down.
        try:
            send_mail(
                subject=f"Booking request {booking.status}",
                message=(
                    f"Your request for {booking.listing.name} has been {booking.status}."
                    + (f"\nManager's note: {response_text}" if response_text else "")
                ),
                from_email=None,
                recipient_list=[booking.customer.email],
                fail_silently=True,
            )
        except Exception:
            pass
        return Response(BookingSerializer(booking).data)


class BookingCancellationView(APIView):
    """Cancel a pending or confirmed booking.

    Subclasses set ``actor`` to ``"customer"`` or ``"manager"``; the same
    rules apply to both, only ownership and who gets notified differ.
    """

    permission_classes = [permissions.IsAuthenticated]
    actor = None

    def post(self, request, pk):
        if self.actor == "customer" and request.user.role != "customer":
            raise PermissionDenied("Only customer accounts can cancel bookings this way.")
        if self.actor == "manager" and request.user.role != "manager":
            raise PermissionDenied("Only event managers can cancel bookings this way.")

        serializer = BookingCancellationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        reason = serializer.validated_data.get("reason", "")
        now = timezone.now()

        with transaction.atomic():
            queryset = Booking.objects.select_related("customer", "listing", "listing__manager").select_for_update()
            if self.actor == "manager":
                queryset = queryset.filter(pk=pk, listing__manager=request.user)
            else:
                queryset = queryset.filter(pk=pk, customer=request.user)
            booking = queryset.first()
            if booking is None:
                return Response({"detail": "Booking not found."}, status=status.HTTP_404_NOT_FOUND)
            if booking.status not in (Booking.Status.PENDING, Booking.Status.CONFIRMED):
                return Response(
                    {"detail": "Only pending or confirmed bookings can be cancelled."},
                    status=status.HTTP_409_CONFLICT,
                )
            if booking.start_at <= now:
                return Response(
                    {"detail": "A booking that has already started cannot be cancelled."},
                    status=status.HTTP_409_CONFLICT,
                )
            booking.status = Booking.Status.CANCELLED
            booking.cancelled_by = request.user
            booking.cancelled_at = now
            booking.cancellation_reason = reason
            booking.save(update_fields=["status", "cancelled_by", "cancelled_at", "cancellation_reason", "updated_at"])

        # Notify the other party; delivery is best-effort like manager decisions.
        if self.actor == "customer":
            recipient = booking.listing.manager.email
            cancelled_by_label = "the customer"
        else:
            recipient = booking.customer.email
            cancelled_by_label = "the event manager"
        try:
            send_mail(
                subject=f"Booking cancelled — {booking.listing.name}",
                message=(
                    f"The booking for {booking.listing.name} has been cancelled by {cancelled_by_label}."
                    + (f"\nReason: {reason}" if reason else "")
                ),
                from_email=None,
                recipient_list=[recipient],
                fail_silently=True,
            )
        except Exception:
            pass
        return Response(BookingSerializer(booking).data)


class CustomerBookingCancellationView(BookingCancellationView):
    actor = "customer"


class ManagerBookingCancellationView(BookingCancellationView):
    actor = "manager"
