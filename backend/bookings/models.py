from django.conf import settings
from django.core.validators import MinValueValidator
from django.db import models

from marketplace.models import Listing


class Booking(models.Model):
    class Status(models.TextChoices):
        PENDING = "pending", "Pending manager review"
        CONFIRMED = "confirmed", "Confirmed"
        DECLINED = "declined", "Declined"
        CANCELLED = "cancelled", "Cancelled"

    customer = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.PROTECT, related_name="bookings")
    listing = models.ForeignKey(Listing, on_delete=models.PROTECT, related_name="bookings")
    event_type = models.CharField(max_length=24, choices=Listing.EventType.choices)
    start_at = models.DateTimeField()
    end_at = models.DateTimeField()
    guests = models.PositiveIntegerField(validators=[MinValueValidator(1)])
    add_ons = models.JSONField(default=list, blank=True)
    message = models.CharField(max_length=1000, blank=True)
    estimated_price = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    status = models.CharField(max_length=16, choices=Status.choices, default=Status.PENDING)
    manager_response = models.CharField(max_length=1000, blank=True)
    cancelled_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        related_name="cancelled_bookings",
        null=True,
        blank=True,
    )
    cancellation_reason = models.CharField(max_length=1000, blank=True)
    cancelled_at = models.DateTimeField(null=True, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["listing", "status", "start_at", "end_at"])]

    def __str__(self):
        return f"Booking {self.pk} — {self.listing.name} ({self.status})"
