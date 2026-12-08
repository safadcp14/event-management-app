from django.urls import path
from .views import (
    BookingDecisionView,
    CustomerBookingCancellationView,
    CustomerBookingListCreateView,
    ManagerBookingCancellationView,
    ManagerBookingListView,
)

urlpatterns = [
    path("bookings/", CustomerBookingListCreateView.as_view(), name="customer-bookings"),
    path("bookings/<int:pk>/cancel/", CustomerBookingCancellationView.as_view(), name="customer-booking-cancel"),
    path("manager/bookings/", ManagerBookingListView.as_view(), name="manager-bookings"),
    path("manager/bookings/<int:pk>/decision/", BookingDecisionView.as_view(), name="manager-booking-decision"),
    path("manager/bookings/<int:pk>/cancel/", ManagerBookingCancellationView.as_view(), name="manager-booking-cancel"),
]
