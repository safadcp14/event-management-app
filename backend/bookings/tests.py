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

    def confirm_booking(self, booking_id):
        self.client.force_authenticate(user=self.manager)
        return self.client.post(
            f"/api/manager/bookings/{booking_id}/decision/",
            {"decision": "accept"},
            format="json",
        )

    def test_customer_can_cancel_pending_request(self):
        requested = self.request_booking()
        self.assertEqual(requested.status_code, 201)

        self.client.force_authenticate(user=self.customer)
        cancelled = self.client.post(
            f"/api/bookings/{requested.data['id']}/cancel/",
            {"reason": "Plans changed"},
            format="json",
        )
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(cancelled.data["status"], Booking.Status.CANCELLED)
        self.assertEqual(cancelled.data["cancellation_reason"], "Plans changed")
        self.assertEqual(cancelled.data["cancelled_by_role"], "customer")
        self.assertEqual(cancelled.data["cancelled_by"], self.customer.pk)
        self.assertIsNotNone(cancelled.data["cancelled_at"])

    def test_customer_can_cancel_confirmed_booking(self):
        requested = self.request_booking()
        self.assertEqual(self.confirm_booking(requested.data["id"]).status_code, 200)

        self.client.force_authenticate(user=self.customer)
        cancelled = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(cancelled.data["status"], Booking.Status.CANCELLED)
        self.assertEqual(cancelled.data["cancelled_by_role"], "customer")

    def test_manager_can_cancel_confirmed_booking(self):
        requested = self.request_booking()
        self.assertEqual(self.confirm_booking(requested.data["id"]).status_code, 200)

        cancelled = self.client.post(
            f"/api/manager/bookings/{requested.data['id']}/cancel/",
            {"reason": "Venue unavailable"},
            format="json",
        )
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(cancelled.data["status"], Booking.Status.CANCELLED)
        self.assertEqual(cancelled.data["cancellation_reason"], "Venue unavailable")
        self.assertEqual(cancelled.data["cancelled_by_role"], "manager")
        self.assertEqual(cancelled.data["cancelled_by"], self.manager.pk)

    def test_manager_can_cancel_pending_request(self):
        requested = self.request_booking()
        self.client.force_authenticate(user=self.manager)
        cancelled = self.client.post(
            f"/api/manager/bookings/{requested.data['id']}/cancel/",
            {},
            format="json",
        )
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(Booking.objects.get(pk=requested.data["id"]).status, Booking.Status.CANCELLED)

    def test_cancelled_booking_frees_date_for_another_request(self):
        first = self.request_booking()
        self.assertEqual(self.confirm_booking(first.data["id"]).status_code, 200)

        other_customer = User.objects.create_user("third@example.com")
        second = self.request_booking(customer=other_customer)
        self.assertEqual(self.confirm_booking(second.data["id"]).status_code, 409)

        self.client.force_authenticate(user=self.manager)
        cancelled = self.client.post(f"/api/manager/bookings/{first.data['id']}/cancel/", {}, format="json")
        self.assertEqual(cancelled.status_code, 200)
        self.assertEqual(self.confirm_booking(second.data["id"]).status_code, 200)

    def test_cannot_cancel_declined_or_already_cancelled_booking(self):
        requested = self.request_booking()
        self.client.force_authenticate(user=self.customer)
        first_cancel = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(first_cancel.status_code, 200)
        second_cancel = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(second_cancel.status_code, 409)

        declined_request = self.request_booking(start=self.start + timedelta(days=1), end=self.end + timedelta(days=1))
        self.client.force_authenticate(user=self.manager)
        declined = self.client.post(
            f"/api/manager/bookings/{declined_request.data['id']}/decision/",
            {"decision": "decline"},
            format="json",
        )
        self.assertEqual(declined.status_code, 200)
        self.client.force_authenticate(user=self.customer)
        cancel_declined = self.client.post(f"/api/bookings/{declined_request.data['id']}/cancel/", {}, format="json")
        self.assertEqual(cancel_declined.status_code, 409)

    def test_customer_cannot_cancel_someone_elses_booking(self):
        requested = self.request_booking()
        other_customer = User.objects.create_user("other@example.com")
        self.client.force_authenticate(user=other_customer)
        response = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(response.status_code, 404)
        self.assertEqual(Booking.objects.get(pk=requested.data["id"]).status, Booking.Status.PENDING)

    def test_manager_cannot_cancel_another_managers_booking(self):
        requested = self.request_booking()
        other_manager = User.objects.create_user("othermanager@example.com", role=User.Role.MANAGER)
        self.client.force_authenticate(user=other_manager)
        response = self.client.post(f"/api/manager/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(response.status_code, 404)

    def test_wrong_role_cannot_use_other_sides_cancel_endpoint(self):
        requested = self.request_booking()
        self.client.force_authenticate(user=self.manager)
        as_customer = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(as_customer.status_code, 403)

        self.client.force_authenticate(user=self.customer)
        as_manager = self.client.post(f"/api/manager/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(as_manager.status_code, 403)

    def test_cannot_cancel_booking_that_has_already_started(self):
        requested = self.request_booking()
        Booking.objects.filter(pk=requested.data["id"]).update(
            start_at=timezone.now() - timedelta(hours=1),
            end_at=timezone.now() + timedelta(hours=2),
        )
        self.client.force_authenticate(user=self.customer)
        response = self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.assertEqual(response.status_code, 409)

    def test_manager_cannot_decide_cancelled_booking(self):
        requested = self.request_booking()
        self.client.force_authenticate(user=self.customer)
        self.client.post(f"/api/bookings/{requested.data['id']}/cancel/", {}, format="json")
        self.client.force_authenticate(user=self.manager)
        decision = self.client.post(
            f"/api/manager/bookings/{requested.data['id']}/decision/",
            {"decision": "accept"},
            format="json",
        )
        self.assertEqual(decision.status_code, 409)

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
