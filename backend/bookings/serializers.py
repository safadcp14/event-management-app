from django.utils import timezone
from rest_framework import serializers

from .models import Booking
from marketplace.models import Listing


class BookingSerializer(serializers.ModelSerializer):
    listing_name = serializers.CharField(source="listing.name", read_only=True)
    customer_email = serializers.EmailField(source="customer.email", read_only=True)
    cancelled_by_role = serializers.SerializerMethodField()

    class Meta:
        model = Booking
        fields = [
            "id", "listing", "listing_name", "customer_email", "event_type", "start_at", "end_at",
            "guests", "add_ons", "message", "estimated_price", "status", "manager_response",
            "cancelled_by", "cancelled_by_role", "cancellation_reason", "cancelled_at",
            "created_at", "updated_at",
        ]
        read_only_fields = [
            "id", "customer_email", "estimated_price", "status", "manager_response",
            "cancelled_by", "cancelled_by_role", "cancellation_reason", "cancelled_at",
            "created_at", "updated_at",
        ]

    def get_cancelled_by_role(self, obj):
        if obj.cancelled_by_id is None:
            return None
        return obj.cancelled_by.role

    def validate(self, attrs):
        request = self.context.get("request")
        if request and request.method == "POST" and request.user.role != "customer":
            raise serializers.ValidationError("Only customer accounts can request bookings.")
        start_at = attrs.get("start_at", getattr(self.instance, "start_at", None))
        end_at = attrs.get("end_at", getattr(self.instance, "end_at", None))
        if start_at and end_at and end_at <= start_at:
            raise serializers.ValidationError({"end_at": "Must be later than start_at."})
        if start_at and start_at <= timezone.now():
            raise serializers.ValidationError({"start_at": "Booking requests must be in the future."})
        listing = attrs.get("listing")
        if listing and not listing.is_published:
            raise serializers.ValidationError({"listing": "This listing is not accepting booking requests."})
        guests = attrs.get("guests")
        if listing and listing.capacity and guests and guests > listing.capacity:
            raise serializers.ValidationError({"guests": "Guest count exceeds this listing's capacity."})
        if listing:
            event_type = attrs.get("event_type")
            if listing.event_types and event_type not in listing.event_types:
                raise serializers.ValidationError({"event_type": "This listing does not support the selected event type."})
            selected = attrs.get("add_ons", [])
            allowed_names = {item.get("name") for item in listing.add_ons if isinstance(item, dict)}
            invalid = [item for item in selected if not isinstance(item, str) or item not in allowed_names]
            if invalid:
                raise serializers.ValidationError({"add_ons": "Select add-ons offered by this listing."})
        return attrs

    def create(self, validated_data):
        listing = validated_data["listing"]
        validated_data["estimated_price"] = listing.price_from
        return super().create(validated_data)


class BookingDecisionSerializer(serializers.Serializer):
    decision = serializers.ChoiceField(choices=["accept", "decline"])
    response = serializers.CharField(required=False, allow_blank=True, max_length=1000)


class BookingCancellationSerializer(serializers.Serializer):
    reason = serializers.CharField(required=False, allow_blank=True, max_length=1000, default="")
