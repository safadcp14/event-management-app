import hashlib
import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.core.mail import send_mail
from django.db import transaction
from django.utils import timezone
from rest_framework import status
from rest_framework.authtoken.models import Token
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView

from .models import EmailOTP, User
from .serializers import (
    EmailSerializer,
    LoginSerializer,
    PasswordResetConfirmSerializer,
    RegisterConfirmSerializer,
)


def _digest(email, code):
    message = f"{email}:{code}".encode()
    return hmac.new(settings.SECRET_KEY.encode(), message, hashlib.sha256).hexdigest()


def _user_payload(user):
    return {"id": user.pk, "email": user.email, "role": user.role}


def _issue_token(user):
    token, _ = Token.objects.get_or_create(user=user)
    return {"token": token.key, "user": _user_payload(user)}


def _create_otp(email, purpose):
    code = f"{secrets.randbelow(1_000_000):06d}"
    now = timezone.now()
    EmailOTP.objects.filter(email=email, purpose=purpose, consumed_at__isnull=True).update(consumed_at=now)
    EmailOTP.objects.create(
        email=email,
        purpose=purpose,
        code_digest=_digest(email, code),
        expires_at=now + timedelta(minutes=settings.OTP_EXPIRY_MINUTES),
    )
    return code


def _send_otp_email(email, code, subject, message):
    try:
        send_mail(
            subject=subject,
            message=message,
            from_email=settings.DEFAULT_FROM_EMAIL,
            recipient_list=[email],
            fail_silently=False,
        )
    except Exception:
        return Response(
            {"detail": "Could not send the verification code. Please try again later."},
            status=status.HTTP_503_SERVICE_UNAVAILABLE,
        )
    return None


def _consume_otp(email, purpose, code):
    now = timezone.now()
    otp = (
        EmailOTP.objects.select_for_update()
        .filter(email=email, purpose=purpose, consumed_at__isnull=True)
        .first()
    )
    if otp is None or otp.expires_at <= now or otp.attempts >= 5:
        return False
    otp.attempts += 1
    valid = hmac.compare_digest(otp.code_digest, _digest(email, code))
    if not valid:
        otp.save(update_fields=["attempts"])
        return False
    otp.consumed_at = now
    otp.save(update_fields=["attempts", "consumed_at"])
    return True


class LoginView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "auth_login"

    def post(self, request):
        serializer = LoginSerializer(data=request.data, context={"request": request})
        if not serializer.is_valid():
            errors = serializer.errors
            detail = errors.get("non_field_errors") or errors.get("detail") or next(iter(errors.values()), None)
            if isinstance(detail, list):
                detail = detail[0] if detail else "Invalid email or password."
            return Response({"detail": detail or "Invalid email or password."}, status=status.HTTP_400_BAD_REQUEST)
        return Response(_issue_token(serializer.validated_data["user"]))



class RegisterRequestView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_request"

    def post(self, request):
        serializer = EmailSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        if User.objects.filter(email=email).exists():
            return Response(
                {"detail": "An account with this email already exists. Sign in or reset your password."},
                status=status.HTTP_400_BAD_REQUEST,
            )
        code = _create_otp(email, EmailOTP.Purpose.REGISTER)
        error = _send_otp_email(
            email,
            code,
            subject="Your Gather registration code",
            message=(
                f"Your registration code is {code}. "
                f"It expires in {settings.OTP_EXPIRY_MINUTES} minutes."
            ),
        )
        if error is not None:
            return error
        return Response({"detail": "If the address can receive mail, a registration code has been sent."})


class RegisterConfirmView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_verify"

    def post(self, request):
        serializer = RegisterConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = serializer.validated_data["code"]
        password = serializer.validated_data["password"]

        with transaction.atomic():
            if not _consume_otp(email, EmailOTP.Purpose.REGISTER, code):
                return Response({"detail": "Invalid or expired code."}, status=status.HTTP_400_BAD_REQUEST)
            if User.objects.filter(email=email).exists():
                return Response(
                    {"detail": "An account with this email already exists."},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            user = User.objects.create_user(
                email=email,
                password=password,
                role=User.Role.CUSTOMER,
            )
            return Response(_issue_token(user), status=status.HTTP_201_CREATED)


class PasswordResetRequestView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_request"

    def post(self, request):
        serializer = EmailSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        user = User.objects.filter(email=email, is_active=True).first()
        if user is not None:
            code = _create_otp(email, EmailOTP.Purpose.RESET)
            error = _send_otp_email(
                email,
                code,
                subject="Your Gather password reset code",
                message=(
                    f"Your password reset code is {code}. "
                    f"It expires in {settings.OTP_EXPIRY_MINUTES} minutes."
                ),
            )
            if error is not None:
                return error
        return Response({"detail": "If an account exists for that email, a reset code has been sent."})


class PasswordResetConfirmView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_verify"

    def post(self, request):
        serializer = PasswordResetConfirmSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = serializer.validated_data["code"]
        password = serializer.validated_data["password"]

        with transaction.atomic():
            if not _consume_otp(email, EmailOTP.Purpose.RESET, code):
                return Response({"detail": "Invalid or expired code."}, status=status.HTTP_400_BAD_REQUEST)
            try:
                user = User.objects.select_for_update().get(email=email)
            except User.DoesNotExist:
                return Response({"detail": "Invalid or expired code."}, status=status.HTTP_400_BAD_REQUEST)
            if not user.is_active:
                return Response({"detail": "This account is inactive."}, status=status.HTTP_403_FORBIDDEN)
            user.set_password(password)
            user.save(update_fields=["password"])
            Token.objects.filter(user=user).delete()
            return Response(_issue_token(user))
