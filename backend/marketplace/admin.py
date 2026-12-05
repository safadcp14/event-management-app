from django.contrib import admin
from .models import AvailabilityBlock, Listing


@admin.register(Listing)
class ListingAdmin(admin.ModelAdmin):
    list_display = ("name", "kind", "city", "manager", "is_published")
    list_filter = ("kind", "city", "is_published")
    search_fields = ("name", "city", "manager__email")


@admin.register(AvailabilityBlock)
class AvailabilityBlockAdmin(admin.ModelAdmin):
    list_display = ("listing", "start_date", "end_date", "reason")
    list_filter = ("start_date", "end_date")
