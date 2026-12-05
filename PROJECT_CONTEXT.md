# Event Management App — Project Context

This file records the agreed high-level product and technical direction. When continuing this project in a new session, read this file first and treat the confirmed decisions below as the source of truth. Do not assume undecided items are settled.

## Product overview

Build an event-services marketplace and booking app for Android. Customers can discover venues and event services, check availability, and send booking requests. Event managers manage their listings, availability, and incoming requests.

The supplied DreamWed image is a **feature reference only**. Infer product capabilities from it, but do not treat it as a request to copy its UI or visual design. The app currently uses **Gather** as a working title; final branding is not confirmed.

## Confirmed product decisions

1. **Email + password authentication:** Customers and managers sign in with email and password. Email OTP is used only for new customer registration and forgot-password flows. Do not use mobile-number OTP.
2. **Manager approval is required:** An available date is not a confirmed booking. A customer submits a booking request, and the event manager must accept it before it is confirmed.
3. **Availability is an indication, not a guarantee:** The backend must check for conflicts again when a manager accepts a request. A confirmed booking must not conflict with another confirmed booking for the same listing/time.
4. **No payment flow has been decided:** The reference shows an estimated price, but not a payment step. Do not assume online payment is part of the MVP.

## Customer capabilities

- Register with email OTP then set a password; sign in afterward with email and password. Forgot password also uses email OTP.
- Browse event categories such as weddings, receptions, engagements, birthdays, anniversaries, and other events.
- Discover and search venues and event-service providers.
- View listing details, photos, descriptions, location, ratings/reviews, capacity, facilities, and available add-on services.
- Save/favorite listings (suggested by the reference image; confirm scope during MVP planning if needed).
- View a calendar or availability for a listing and choose an event date/time.
- Submit a booking request with relevant details such as event type, date/time, guest count, and requested add-ons.
- Review the request and any estimated price before submitting it.
- Track bookings and their status, and receive updates when a manager responds.

## Event manager capabilities

- Sign in with email and password (account provisioned by an admin with a password) and manage a provider/manager profile.
- Create and update venue or service listings, including descriptions, photos, facilities, location, and capacity.
- Configure prices and optional add-on services.
- Manage availability, including marking dates/times available, booked, or unavailable.
- View incoming booking requests and their event details.
- Accept or decline a request. Acceptance confirms the booking only after the backend verifies there is no scheduling conflict.
- View upcoming and past bookings and keep availability consistent with confirmed bookings.
- Send booking status updates to customers through app notifications and/or email; the exact notification channels are undecided.

## Booking flow and status

1. Customer checks a listing's availability and selects event details.
2. Customer submits a booking **request**; the request is not confirmed merely because the date appeared available.
3. The request is shown as **Pending** while the manager reviews it.
4. The manager either accepts or declines it.
5. If accepted and there is no conflict, it becomes **Confirmed** and the customer is notified. If declined, the customer is notified and the date remains available unless another booking or manager block applies.

The exact handling of multiple simultaneous pending requests, cancellations, rescheduling, deposits, and refunds has not been decided. Define these before implementing those cases.

## Suggested MVP scope

Prioritize one complete, connected workflow:

1. Email + password authentication (OTP for customer signup and password reset).
2. Customer event-category browsing and venue/service listing search.
3. Listing details and availability calendar.
4. Booking request submission and customer booking-status view.
5. Manager listing/availability management and pending-request review with accept/decline.
6. Conflict validation and customer notification of the manager's decision.

Reviews, favorites, advanced search, broader service-provider categories, payments, and platform administration can be considered after the core booking flow works. Keep them as candidates, not commitments, unless confirmed.

## Technical direction

- **Mobile:** Flutter, Android target.
- **Backend:** Python with Django; expose an API for the Flutter app.
- **Database:** SQLite for this hobby project, stored locally as `backend/db.sqlite3`.
- **Build automation:** Use GitHub Actions to install Flutter/Android build dependencies on hosted runners and produce Android build artifacts (APK and/or AAB). The developer currently does not have the Flutter build chain installed locally.
- **Repository:** Git repository on the `main` branch. The SQLite Django backend is committed; the Flutter app is in progress in the working tree.

SQLite is built into Python, so no separate database server or Docker setup is needed for local development. The database file is ignored by Git. Since this is a hobby project, prefer the simpler setup unless a concrete need for MySQL emerges later.

## Implementation status (current repository)

A first backend scaffold/vertical slice has been started in `backend/`:

- Django REST API with custom email-based user model, password login, customer register (OTP + password), and password-reset (OTP + password) endpoints.
- Development OTP emails print to the Django terminal by default; SMTP can be configured through environment variables.
- Token authentication after password login, registration confirm, or password-reset confirm.
- Listing browse/detail and manager listing endpoints; managers are provisioned by an administrator for now, not by self-selected client role.
- Availability block management and a public view of blocked dates/confirmed bookings.
- Booking request create/list and manager accept/decline. Requests start pending; acceptance rechecks confirmed-booking and blocked-date conflicts.
- SQLite is the default and only configured database; no external database service is required.
- Backend GitHub Actions checks run Django system checks, migration drift checks, and tests.
- Initial API details and backend setup commands are in `README.md`.
- Flutter client in `mobile/` supports password sign-in, customer OTP registration/forgot-password, listing browse/detail/availability/request/status views, and manager request decisions/listing creation/date blocks.
- GitHub Actions workflow in `.github/workflows/android.yml` generates the Android project, runs Flutter analysis/tests, and builds a downloadable APK.

Initial automated backend checks pass using SQLite: Django system check, migration consistency, and auth/booking tests for password login, customer OTP registration, password reset, and booking pending/acceptance/conflict behavior. Flutter is not installed locally, so the app has not yet been run or analyzed here; the Android workflow is intended to do that on GitHub Actions. No Git remote is configured yet, so the Android workflow cannot be triggered until this repository is connected to GitHub.

This is a hobby-project scaffold. Keep the setup lightweight; add deployment/security complexity only if the project later needs it.

## Recommended implementation order

1. Run the Android GitHub Actions workflow (or install Flutter locally later) to validate and build the Flutter client.
2. Connect a real/reachable backend URL for device use; the default `10.0.2.2` URL is for an Android emulator running on the same computer as Django.
3. Continue improving listing edit/publish, photos, booking-date handling, and manager/customer feedback based on testing.

## Open decisions

- Final app name and branding.
- Exact email OTP delivery provider and operational details for registration/password-reset (expiry, resend limits, email templates).
- Whether managers use the same Flutter app with role-based access or a separate manager client.
- API style and deployment/hosting choices.
- How pending requests affect availability and how simultaneous requests are resolved.
- Cancellation, rescheduling, payments/deposits, and refunds.
- Whether the sample Kerala locations, INR pricing, and localization in the reference are actual launch requirements or just example content.
