from datetime import timedelta
from decimal import Decimal

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from accounts.models import User
from marketplace.models import AvailabilityBlock, Listing
from .models import Booking


class BookingWorkflowTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.customer = User.objects.create_user("customer@example.com")
        self.manager = User.objects.create_user("manager@example.com", role=User.Role.MANAGER)
        self.listing = Listing.objects.create(
            manager=self.manager,
            kind=Listing.Kind.VENUE,
            name="Test Hall",
            city="Kozhikode",
            capacity=500,
            price_from=Decimal("50000.00"),
            is_published=True,
        )
        self.start = timezone.now() + timedelta(days=5)
        self.end = self.start + timedelta(hours=6)

    def request_booking(self, customer=None, start=None, end=None):
        self.client.force_authenticate(user=customer or self.customer)
        return self.client.post(
            "/api/bookings/",
            {
                "listing": self.listing.pk,
                "event_type": "wedding",
                "start_at": (start or self.start).isoformat(),
                "end_at": (end or self.end).isoformat(),
                "guests": 300,
                "add_ons": [],
            },
            format="json",
        )

    def test_request_stays_pending_until_manager_accepts(self):
        requested = self.request_booking()
        self.assertEqual(requested.status_code, 201)
        self.assertEqual(requested.data["status"], Booking.Status.PENDING)

        self.client.force_authenticate(user=self.manager)
        decision = self.client.post(
            f"/api/manager/bookings/{requested.data['id']}/decision/",
            {"decision": "accept"},
            format="json",
        )
        self.assertEqual(decision.status_code, 200)
        self.assertEqual(decision.data["status"], Booking.Status.CONFIRMED)

    def test_manager_cannot_confirm_overlapping_request(self):
        first = self.request_booking()
        self.assertEqual(first.status_code, 201)

        second_customer = User.objects.create_user("second@example.com")
        second = self.request_booking(customer=second_customer)
        self.assertEqual(second.status_code, 201)
        self.assertEqual(second.data["status"], Booking.Status.PENDING)

        self.client.force_authenticate(user=self.manager)
        first_accept = self.client.post(
            f"/api/manager/bookings/{first.data['id']}/decision/",
            {"decision": "accept"},
            format="json",
        )
        second_accept = self.client.post(
            f"/api/manager/bookings/{second.data['id']}/decision/",
            {"decision": "accept"},
            format="json",
        )
        self.assertEqual(first_accept.status_code, 200)
        self.assertEqual(second_accept.status_code, 409)
        self.assertEqual(Booking.objects.get(pk=second.data["id"]).status, Booking.Status.PENDING)

    def test_manager_cannot_confirm_blocked_date(self):
        requested = self.request_booking()
        AvailabilityBlock.objects.create(
            listing=self.listing,
            start_date=self.start.date(),
            end_date=self.end.date(),
            reason="Maintenance",
        )
        self.client.force_authenticate(user=self.manager)
        decision = self.client.post(
            f"/api/manager/bookings/{requested.data['id']}/decision/",
            {"decision": "accept"},
            format="json",
        )
        self.assertEqual(decision.status_code, 409)
        self.assertEqual(Booking.objects.get(pk=requested.data["id"]).status, Booking.Status.PENDING)
