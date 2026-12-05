import hashlib
import hmac
import secrets
from datetime import timedelta

from django.conf import settings
from django.core.mail import send_mail
from django.db import transaction
from django.utils import timezone
from rest_framework import status
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle
from rest_framework.views import APIView
from rest_framework.authtoken.models import Token

from .models import EmailOTP, User
from .serializers import RequestOTPSerializer, VerifyOTPSerializer


def _digest(email, code):
    message = f"{email}:{code}".encode()
    return hmac.new(settings.SECRET_KEY.encode(), message, hashlib.sha256).hexdigest()


class RequestOTPView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_request"

    def post(self, request):
        serializer = RequestOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = f"{secrets.randbelow(1_000_000):06d}"
        now = timezone.now()
        EmailOTP.objects.filter(email=email, consumed_at__isnull=True).update(consumed_at=now)
        EmailOTP.objects.create(
            email=email,
            code_digest=_digest(email, code),
            expires_at=now + timedelta(minutes=settings.OTP_EXPIRY_MINUTES),
        )
        try:
            send_mail(
                subject="Your sign-in code",
                message=f"Your one-time sign-in code is {code}. It expires in {settings.OTP_EXPIRY_MINUTES} minutes.",
                from_email=settings.DEFAULT_FROM_EMAIL,
                recipient_list=[email],
                fail_silently=False,
            )
        except Exception:
            return Response(
                {"detail": "Could not send the sign-in code. Please try again later."},
                status=status.HTTP_503_SERVICE_UNAVAILABLE,
            )
        return Response({"detail": "If the address can receive mail, a sign-in code has been sent."})


class VerifyOTPView(APIView):
    permission_classes = [AllowAny]
    authentication_classes = []
    throttle_classes = [ScopedRateThrottle]
    throttle_scope = "otp_verify"

    def post(self, request):
        serializer = VerifyOTPSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        email = serializer.validated_data["email"]
        code = serializer.validated_data["code"]
        now = timezone.now()

        with transaction.atomic():
            otp = EmailOTP.objects.select_for_update().filter(email=email, consumed_at__isnull=True).first()
            if otp is None or otp.expires_at <= now or otp.attempts >= 5:
                return Response({"detail": "Invalid or expired code."}, status=status.HTTP_400_BAD_REQUEST)
            otp.attempts += 1
            valid = hmac.compare_digest(otp.code_digest, _digest(email, code))
            if not valid:
                otp.save(update_fields=["attempts"])
                return Response({"detail": "Invalid or expired code."}, status=status.HTTP_400_BAD_REQUEST)
            otp.consumed_at = now
            otp.save(update_fields=["attempts", "consumed_at"])

            user, _ = User.objects.get_or_create(email=email)
            if not user.is_active:
                return Response({"detail": "This account is inactive."}, status=status.HTTP_403_FORBIDDEN)
            token, _ = Token.objects.get_or_create(user=user)

        return Response({
            "token": token.key,
            "user": {"id": user.pk, "email": user.email, "role": user.role},
        })
