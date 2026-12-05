from datetime import date

from django.db.models import Q
from rest_framework import generics, permissions, status
from rest_framework.exceptions import PermissionDenied
from rest_framework.response import Response
from rest_framework.views import APIView

from bookings.models import Booking
from .models import AvailabilityBlock, Listing
from .serializers import AvailabilityBlockSerializer, ListingSerializer


class ListingListCreateView(generics.ListCreateAPIView):
    serializer_class = ListingSerializer

    def get_queryset(self):
        queryset = Listing.objects.select_related("manager")
        if self.request.method == "POST" and self.request.user.is_authenticated:
            return queryset.filter(manager=self.request.user)
        queryset = queryset.filter(is_published=True)
        kind = self.request.query_params.get("kind")
        city = self.request.query_params.get("city")
        search = self.request.query_params.get("search")
        if kind:
            queryset = queryset.filter(kind=kind)
        if city:
            queryset = queryset.filter(city__icontains=city)
        if search:
            queryset = queryset.filter(Q(name__icontains=search) | Q(description__icontains=search) | Q(city__icontains=search))
        return queryset

    def get_permissions(self):
        return [permissions.IsAuthenticated()] if self.request.method == "POST" else [permissions.AllowAny()]

    def perform_create(self, serializer):
        if self.request.user.role != "manager":
            raise PermissionDenied("Only event managers can create listings.")
        serializer.save(manager=self.request.user)


class ListingDetailView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = ListingSerializer

    def get_queryset(self):
        queryset = Listing.objects.select_related("manager")
        if self.request.method in ("GET", "HEAD", "OPTIONS"):
            if self.request.user.is_authenticated:
                return queryset.filter(Q(is_published=True) | Q(manager=self.request.user))
            return queryset.filter(is_published=True)
        return queryset.filter(manager=self.request.user)

    def get_permissions(self):
        if self.request.method in ("GET", "HEAD", "OPTIONS"):
            return [permissions.AllowAny()]
        return [permissions.IsAuthenticated()]


class ManagerListingListView(generics.ListAPIView):
    serializer_class = ListingSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if self.request.user.role != "manager":
            return Listing.objects.none()
        return Listing.objects.filter(manager=self.request.user)


class AvailabilityView(APIView):
    permission_classes = [permissions.AllowAny]

    def get(self, request, listing_id):
        try:
            listing = Listing.objects.get(pk=listing_id, is_published=True)
        except Listing.DoesNotExist:
            return Response({"detail": "Listing not found."}, status=status.HTTP_404_NOT_FOUND)
        try:
            start = date.fromisoformat(request.query_params["start"])
            end = date.fromisoformat(request.query_params["end"])
        except (KeyError, ValueError):
            return Response({"detail": "Provide start and end as ISO dates (YYYY-MM-DD)."}, status=status.HTTP_400_BAD_REQUEST)
        if end < start or (end - start).days > 366:
            return Response({"detail": "Date range must be valid and no longer than 366 days."}, status=status.HTTP_400_BAD_REQUEST)

        busy = []
        blocks = AvailabilityBlock.objects.filter(listing=listing, start_date__lte=end, end_date__gte=start)
        busy.extend({"start_date": item.start_date, "end_date": item.end_date, "reason": "unavailable"} for item in blocks)
        bookings = Booking.objects.filter(
            listing=listing,
            status=Booking.Status.CONFIRMED,
            start_at__date__lte=end,
            end_at__date__gte=start,
        )
        busy.extend({"start_at": item.start_at, "end_at": item.end_at, "reason": "booked"} for item in bookings)
        return Response({"listing_id": listing.pk, "start": start, "end": end, "busy": busy})


class ManagerAvailabilityBlockView(generics.ListCreateAPIView):
    serializer_class = AvailabilityBlockSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if self.request.user.role != "manager":
            return AvailabilityBlock.objects.none()
        return AvailabilityBlock.objects.filter(listing__manager=self.request.user).select_related("listing")

    def perform_create(self, serializer):
        if self.request.user.role != "manager":
            raise PermissionDenied("Only event managers can block dates.")
        serializer.save()


class ManagerAvailabilityBlockDetailView(generics.DestroyAPIView):
    serializer_class = AvailabilityBlockSerializer
    permission_classes = [permissions.IsAuthenticated]

    def get_queryset(self):
        if self.request.user.role != "manager":
            return AvailabilityBlock.objects.none()
        return AvailabilityBlock.objects.filter(listing__manager=self.request.user)
