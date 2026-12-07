from rest_framework import serializers
from bookings.models import Booking
from .models import AvailabilityBlock, Listing


class ListingSerializer(serializers.ModelSerializer):
    manager_email = serializers.EmailField(source="manager.email", read_only=True)
    image_url = serializers.SerializerMethodField()
    photo = serializers.ImageField(write_only=True, required=False, allow_empty_file=False, max_length=None)

    def get_image_url(self, obj):
        if obj.photo:
            url = obj.photo.url
            request = self.context.get("request")
            return request.build_absolute_uri(url) if request else url
        return obj.image_url

    class Meta:
        model = Listing
        fields = [
            "id", "manager_email", "kind", "name", "description", "city", "region", "address",
            "capacity", "price_from", "facilities", "event_types", "add_ons", "image_url", "photo",
            "is_published", "created_at", "updated_at",
        ]
        read_only_fields = ["id", "manager_email", "created_at", "updated_at"]

    def validate(self, attrs):
        request = self.context.get("request")
        if request and request.method == "POST" and request.user.role != "manager":
            raise serializers.ValidationError("Only event managers can create listings.")
        return attrs


class AvailabilityBlockSerializer(serializers.ModelSerializer):
    class Meta:
        model = AvailabilityBlock
        fields = ["id", "listing", "start_date", "end_date", "reason", "created_at"]
        read_only_fields = ["id", "created_at"]

    def validate(self, attrs):
        if attrs["end_date"] < attrs["start_date"]:
            raise serializers.ValidationError("end_date must be on or after start_date.")
        listing = attrs.get("listing") or getattr(self.instance, "listing", None)
        request = self.context.get("request")
        if listing and request and listing.manager_id != request.user.id:
            raise serializers.ValidationError("You can only manage availability for your own listing.")
        start_date = attrs.get("start_date", getattr(self.instance, "start_date", None))
        end_date = attrs.get("end_date", getattr(self.instance, "end_date", None))
        if listing and start_date and end_date:
            confirmed = Booking.objects.filter(
                listing=listing,
                status=Booking.Status.CONFIRMED,
                start_at__date__lte=end_date,
                end_at__date__gte=start_date,
            ).exists()
            if confirmed:
                raise serializers.ValidationError("Cannot block dates that overlap a confirmed booking.")
        return attrs
