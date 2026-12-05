from django.core.mail import send_mail
from django.db import transaction
from django.utils import timezone
from rest_framework import generics, permissions, status
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from marketplace.models import AvailabilityBlock, Listing
from .models import Booking
from .serializers import BookingDecisionSerializer, BookingSerializer


class CustomerBookingListCreateView(generics.ListCreateAPIView):
    serializer_class = BookingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        return Booking.objects.filter(customer=self.request.user).select_related("listing", "customer")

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
        queryset = Booking.objects.filter(listing__manager=self.request.user).select_related("listing", "customer")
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
