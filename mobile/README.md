# Flutter app

This directory contains the Flutter Android client. A local Flutter SDK is not required to get an APK: GitHub Actions installs Flutter, generates the Android platform project, runs analysis/tests, builds a release APK, and attaches it to the workflow run as an artifact.

## Backend address

The default API address is the production backend, `https://safad123.pythonanywhere.com/api` (hosted on PythonAnywhere free — see `DEPLOY_PYTHONANYWHERE.md`). For local development against a Django server on the same computer, use the Android emulator address `http://10.0.2.2:8000/api` via `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api`. Start Django with:

```bash
cd backend
source .venv/bin/activate
python manage.py runserver 0.0.0.0:8000
```

For a physical phone, use your computer's LAN IP (for example `http://192.168.1.20:8000/api`) and pass it to Flutter as `--dart-define=API_BASE_URL=...`. For a remotely installed APK, configure a reachable API URL in GitHub repository variable `API_BASE_URL` under **Settings → Secrets and variables → Actions → Variables** before running the Android workflow. The backend must be reachable from the phone.

Registration and password-reset OTP emails use Django's console backend by default. When testing locally, retrieve the six-digit code from the terminal running Django.

## Current app flow

- Email and password sign-in for customers and managers.
- New customers: email OTP, then set a password. Forgot password uses the same OTP + new password flow.
- Customer: browse/search/filter listings, view details and availability, submit a booking request, track pending/confirmed/declined/cancelled bookings, and cancel a pending or confirmed booking.
- Manager: view booking requests, accept/decline, cancel a confirmed booking, create listings, and block unavailable date ranges.
- Managers are assigned the `manager` role in Django admin for now; create them with email, role, and password. New listings can be published by an admin from `/admin/`.
