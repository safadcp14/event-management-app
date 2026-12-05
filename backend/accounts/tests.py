from django.core import mail
from django.test import TestCase, override_settings
from rest_framework.authtoken.models import Token
from rest_framework.test import APIClient

from .forms import UserCreationForm
from .models import User


@override_settings(EMAIL_BACKEND="django.core.mail.backends.locmem.EmailBackend")
class PasswordAuthTests(TestCase):
    def setUp(self):
        self.client = APIClient()

    def _otp_from_mail(self):
        return mail.outbox[-1].body.split("code is ")[1].split(".")[0]

    def test_manager_admin_creation_sets_password(self):
        form = UserCreationForm(
            data={
                "email": "manager@example.com",
                "role": User.Role.MANAGER,
                "password1": "StrongPass123!",
                "password2": "StrongPass123!",
            }
        )
        self.assertTrue(form.is_valid(), form.errors)
        user = form.save()
        self.assertEqual(user.role, User.Role.MANAGER)
        self.assertTrue(user.check_password("StrongPass123!"))

    def test_customer_register_with_otp_then_password_login(self):
        request = self.client.post(
            "/api/auth/register/request/",
            {"email": "Person@Example.com"},
            format="json",
        )
        self.assertEqual(request.status_code, 200)
        self.assertEqual(len(mail.outbox), 1)
        code = self._otp_from_mail()

        confirm = self.client.post(
            "/api/auth/register/confirm/",
            {"email": "person@example.com", "code": code, "password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(confirm.status_code, 201)
        self.assertIn("token", confirm.data)
        self.assertEqual(confirm.data["user"]["role"], User.Role.CUSTOMER)

        login = self.client.post(
            "/api/auth/login/",
            {"email": "person@example.com", "password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(login.status_code, 200)
        self.assertIn("token", login.data)

    def test_register_rejects_existing_email(self):
        User.objects.create_user(email="taken@example.com", password="StrongPass123!")
        response = self.client.post(
            "/api/auth/register/request/",
            {"email": "taken@example.com"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)

    def test_manager_password_login(self):
        User.objects.create_user(
            email="manager@example.com",
            password="StrongPass123!",
            role=User.Role.MANAGER,
        )
        response = self.client.post(
            "/api/auth/login/",
            {"email": "manager@example.com", "password": "StrongPass123!"},
            format="json",
        )
        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["user"]["role"], User.Role.MANAGER)

    def test_password_reset_sets_new_password_and_revokes_old_token(self):
        user = User.objects.create_user(email="person@example.com", password="OldPass123!")
        old_token = Token.objects.create(user=user)

        request = self.client.post(
            "/api/auth/password-reset/request/",
            {"email": "person@example.com"},
            format="json",
        )
        self.assertEqual(request.status_code, 200)
        code = self._otp_from_mail()

        confirm = self.client.post(
            "/api/auth/password-reset/confirm/",
            {"email": "person@example.com", "code": code, "password": "NewPass123!"},
            format="json",
        )
        self.assertEqual(confirm.status_code, 200)
        self.assertIn("token", confirm.data)
        self.assertFalse(Token.objects.filter(key=old_token.key).exists())

        bad_login = self.client.post(
            "/api/auth/login/",
            {"email": "person@example.com", "password": "OldPass123!"},
            format="json",
        )
        self.assertEqual(bad_login.status_code, 400)

        good_login = self.client.post(
            "/api/auth/login/",
            {"email": "person@example.com", "password": "NewPass123!"},
            format="json",
        )
        self.assertEqual(good_login.status_code, 200)

    def test_register_otp_cannot_be_reused(self):
        self.client.post("/api/auth/register/request/", {"email": "person@example.com"}, format="json")
        code = self._otp_from_mail()
        payload = {"email": "person@example.com", "code": code, "password": "StrongPass123!"}
        self.assertEqual(self.client.post("/api/auth/register/confirm/", payload, format="json").status_code, 201)
        self.assertEqual(self.client.post("/api/auth/register/confirm/", payload, format="json").status_code, 400)

    def test_invalid_login(self):
        User.objects.create_user(email="person@example.com", password="StrongPass123!")
        response = self.client.post(
            "/api/auth/login/",
            {"email": "person@example.com", "password": "wrong-password"},
            format="json",
        )
        self.assertEqual(response.status_code, 400)
