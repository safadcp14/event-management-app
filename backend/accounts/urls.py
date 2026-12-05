from django.urls import path

from .views import (
    LoginView,
    PasswordResetConfirmView,
    PasswordResetRequestView,
    RegisterConfirmView,
    RegisterRequestView,
)

urlpatterns = [
    path("login/", LoginView.as_view(), name="login"),
    path("register/request/", RegisterRequestView.as_view(), name="register-request"),
    path("register/confirm/", RegisterConfirmView.as_view(), name="register-confirm"),
    path("password-reset/request/", PasswordResetRequestView.as_view(), name="password-reset-request"),
    path("password-reset/confirm/", PasswordResetConfirmView.as_view(), name="password-reset-confirm"),
]
