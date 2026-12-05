from django.urls import path
from .views import RequestOTPView, VerifyOTPView

urlpatterns = [
    path("email-otp/request/", RequestOTPView.as_view(), name="request-email-otp"),
    path("email-otp/verify/", VerifyOTPView.as_view(), name="verify-email-otp"),
]
