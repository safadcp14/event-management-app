from django.core import mail
from django.test import TestCase, override_settings
from rest_framework.test import APIClient

from .models import User


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class EmailOTPTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    def test_email_otp_sign_in_creates_customer_and_returns_token(self):
        response = self.client.post("/api/auth/email-otp/request/", {"email": "Person@Example.com"}, format="json")
        self.assertEqual(response.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)
        code = mail.outbox[0].body.split("code is ")[1].split(".")[0]

        verify = self.client.post(
            "/api/auth/email-otp/verify/",
            {"email": "person@example.com", "code": code},
            format="json",
        )
        self.assertEqual(verify.status_code, 200)
        self.assertIn("token", verify.data)
        self.assertEqual(verify.data["user"]["role"], User.Role.CUSTOMER)
        self.assertTrue(User.objects.filter(email="person@example.com").exists())

    def test_otp_cannot_be_reused(self):
        self.client.post("/api/auth/email-otp/request/", {"email": "person@example.com"}, format="json")
        code = mail.outbox[0].body.split("code is ")[1].split(".")[0]
        url = "/api/auth/email-otp/verify/"
        payload = {"email": "person@example.com", "code": code}
        self.assertEqual(self.client.post(url, payload, format="json").status_code, 200)
        self.assertEqual(self.client.post(url, payload, format="json").status_code, 400)
