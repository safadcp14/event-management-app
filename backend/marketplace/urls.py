from django.urls import path
from .views import AvailabilityView, ListingDetailView, ListingListCreateView, ManagerListingListView, ManagerAvailabilityBlockView, ManagerAvailabilityBlockDetailView

urlpatterns = [
    path("listings/", ListingListCreateView.as_view(), name="listing-list"),
    path("listings/<int:pk>/", ListingDetailView.as_view(), name="listing-detail"),
    path("listings/<int:listing_id>/availability/", AvailabilityView.as_view(), name="listing-availability"),
    path("manager/listings/", ManagerListingListView.as_view(), name="manager-listings"),
    path("manager/availability-blocks/", ManagerAvailabilityBlockView.as_view(), name="manager-availability-blocks"),
    path("manager/availability-blocks/<int:pk>/", ManagerAvailabilityBlockDetailView.as_view(), name="manager-availability-block-detail"),
]
