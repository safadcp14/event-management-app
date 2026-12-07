from django.conf import settings
from django.core.validators import MinValueValidator
from django.db import models


class Listing(models.Model):
    class Kind(models.TextChoices):
        VENUE = "venue", "Venue"
        CATERING = "catering", "Catering"
        DECORATION = "decoration", "Decoration"
        PHOTOGRAPHY = "photography", "Photography"
        OTHER = "other", "Other service"

    class EventType(models.TextChoices):
        WEDDING = "wedding", "Wedding"
        RECEPTION = "reception", "Reception"
        ENGAGEMENT = "engagement", "Engagement"
        BIRTHDAY = "birthday", "Birthday"
        ANNIVERSARY = "anniversary", "Anniversary"
        OTHER = "other", "Other"

    manager = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="listings")
    kind = models.CharField(max_length=20, choices=Kind.choices, default=Kind.VENUE)
    name = models.CharField(max_length=160)
    description = models.TextField(blank=True)
    city = models.CharField(max_length=100)
    region = models.CharField(max_length=100, blank=True)
    address = models.CharField(max_length=255, blank=True)
    capacity = models.PositiveIntegerField(null=True, blank=True)
    price_from = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True, validators=[MinValueValidator(0)])
    facilities = models.JSONField(default=list, blank=True)
    event_types = models.JSONField(default=list, blank=True)
    add_ons = models.JSONField(default=list, blank=True)
    image_url = models.URLField(blank=True)
    photo = models.ImageField(upload_to="listings/", blank=True)
    is_published = models.BooleanField(default=False)
    created_at = models.DateTimeField(auto_now_add=True)
    updated_at = models.DateTimeField(auto_now=True)

    class Meta:
        ordering = ["name"]
        indexes = [models.Index(fields=["is_published", "kind", "city"])]

    def __str__(self):
        return self.name


class AvailabilityBlock(models.Model):
    listing = models.ForeignKey(Listing, on_delete=models.CASCADE, related_name="availability_blocks")
    start_date = models.DateField()
    end_date = models.DateField()
    reason = models.CharField(max_length=160, blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ["start_date"]
        constraints = [models.CheckConstraint(condition=models.Q(end_date__gte=models.F("start_date")), name="block_end_after_start")]

    def __str__(self):
        return f"{self.listing}: {self.start_date} - {self.end_date}"
