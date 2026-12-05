from django.urls import path
from .views import BookingDecisionView, CustomerBookingListCreateView, ManagerBookingListView

urlpatterns = [
    path("bookings/", CustomerBookingListCreateView.as_view(), name="customer-bookings"),
    path("manager/bookings/", ManagerBookingListView.as_view(), name="manager-bookings"),
    path("manager/bookings/<int:pk>/decision/", BookingDecisionView.as_view(), name="manager-booking-decision"),
]
