# Event Management Platform

An event-services marketplace with a Flutter Android client and a Django API. See [PROJECT_CONTEXT.md](PROJECT_CONTEXT.md) for the agreed product behavior and open decisions.

## Repository layout

- `backend/` — Django REST API
- `mobile/` — Flutter Android app (working title: Gather)
- `.github/workflows/` — backend checks and Android APK build

## Start the backend

Requirements: Python 3.11+.

```bash
cd backend
cp .env.example .env
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
```

SQLite is built into Python, so no database server or Docker setup is needed. The example `.env` allows the Android emulator host `10.0.2.2`; if testing on a physical phone, add your computer's LAN IP to `DJANGO_ALLOWED_HOSTS` in `backend/.env`. Then from `backend/`:

```bash
python manage.py migrate
python manage.py createsuperuser
python manage.py runserver 0.0.0.0:8000
```

Manager access is deliberately granted by an administrator, not by a client-selected role. In Django admin (`/admin/`), edit the manager's account and set its role to `manager`. Use the admin panel to create/publish initial listings. For production, add a reviewed manager onboarding/approval flow before allowing public provider registration.

API root: `http://127.0.0.1:8000/api/`

## Initial API

- `GET /api/health/` — health check
- `POST /api/auth/email-otp/request/` — JSON `{ "email": "you@example.com" }`
- `POST /api/auth/email-otp/verify/` — JSON `{ "email": "you@example.com", "code": "123456" }`; returns a token
- `GET /api/listings/?city=Kozhikode&kind=venue&search=hall` — public published listings
- `GET /api/listings/{id}/` — listing details
- `GET /api/listings/{id}/availability/?start=2026-12-01&end=2026-12-31` — confirmed bookings and manager-blocked dates
- `POST /api/bookings/` — authenticated customer submits a pending request
- `GET /api/bookings/` — customer's own requests/bookings
- `GET /api/manager/listings/` — manager's listings
- `GET /api/manager/bookings/?status=pending` — manager's requests
- `POST /api/manager/bookings/{id}/decision/` — JSON `{ "decision": "accept" }` or `{ "decision": "decline", "response": "..." }`
- `POST /api/manager/availability-blocks/` — manager blocks a listing date range

Authenticated requests use `Authorization: Token <token>`. Public availability is not a booking guarantee; manager acceptance checks conflicts again.

The app uses SQLite by default. Its database file is `backend/db.sqlite3` and is ignored by Git.

Email OTP delivery uses the console by default, so codes print in the runserver terminal. Configure SMTP environment variables in `backend/.env` later if you want OTPs delivered to a real inbox.
