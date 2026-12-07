# Deploying the backend on PythonAnywhere (free)

Target URL: `https://<username>.pythonanywhere.com/api/`
Replace `<username>` with your PythonAnywhere username throughout.

## 1. Create the account

1. Sign up at <https://www.pythonanywhere.com> on the **Beginner (free)** plan and verify your email.
2. Note your username — your site will be `<username>.pythonanywhere.com`.

## 2. Clone the code and create a virtualenv (Bash console on PythonAnywhere)

```bash
git clone https://github.com/safadcp14/event-management-app.git
cd event-management-app/backend
mkvirtualenv --python=$(which python3.11) gather-env
pip install -r requirements.txt
```

## 3. Create the production `.env` (in `backend/`)

Generate a fresh secret key (do **not** reuse the laptop one):

```bash
python3 -c "import secrets; print(secrets.token_urlsafe(50))"
```

Create `backend/.env` (use the PA Files editor or `nano .env`) with:

```ini
DJANGO_SECRET_KEY=<paste generated secret>
DJANGO_DEBUG=false
DJANGO_ALLOWED_HOSTS=<username>.pythonanywhere.com
DJANGO_CSRF_TRUSTED_ORIGINS=https://<username>.pythonanywhere.com

EMAIL_BACKEND=smtp
EMAIL_HOST=smtp.gmail.com
EMAIL_PORT=587
EMAIL_USE_TLS=true
EMAIL_HOST_USER=sayooj.chimmini8848@gmail.com
EMAIL_HOST_PASSWORD=<same Gmail App Password as on the laptop>
DEFAULT_FROM_EMAIL=sayooj.chimmini8848@gmail.com
OTP_EXPIRY_MINUTES=10
```

Never commit this `.env` — it is already covered by `.gitignore`.

## 4. Migrate, collect static, create admin

Still in the Bash console (virtualenv active):

```bash
python manage.py migrate
python manage.py collectstatic --noinput
python manage.py createsuperuser
```

## 5. Configure the web app (Web tab)

1. **Add a new web app** → Manual configuration → Python **3.11**.
2. **WSGI configuration file**: edit the file it points to
   (`/var/www/<username>_pythonanywhere_com_wsgi.py`) to contain:

   ```python
   import os
   import sys

   path = "/home/<username>/event-management-app/backend"
   if path not in sys.path:
       sys.path.insert(0, path)

   os.environ["DJANGO_SETTINGS_MODULE"] = "config.settings"

   from django.core.wsgi import get_wsgi_application
   application = get_wsgi_application()
   ```

3. **Virtual environment**: enter the path shown by `workon gather-env`
   (usually `/home/<username>/.virtualenvs/gather-env`).
4. **Static files**: add two mappings
   - URL `/static/` → `/home/<username>/event-management-app/backend/staticfiles`
   - URL `/media/` → `/home/<username>/event-management-app/backend/media`
5. Enable **Force HTTPS**, then click **Reload**.

## 6. Verify

- `https://<username>.pythonanywhere.com/api/health/` returns OK.
- `https://<username>.pythonanywhere.com/admin/` accepts the superuser from step 4.
- Register a test customer in the app — the OTP should arrive from Gmail.

## 7. Point the Flutter app at production

Rebuild the APK with the production base URL (see `mobile/lib/api_client.dart`):

```bash
flutter build apk --dart-define=API_BASE_URL=https://<username>.pythonanywhere.com/api
```

## 8. Updating later

```bash
cd event-management-app && git pull
cd backend && workon gather-env
pip install -r requirements.txt
python manage.py migrate
python manage.py collectstatic --noinput
```

Then click **Reload** on the Web tab.

## Free-tier reminders

- Monthly “keep this web app alive” email — click the link or the app stops.
- 512 MB disk is shared by code, virtualenv, SQLite DB and uploaded photos.
- Only Gmail SMTP outbound email is allowed on free accounts (which is what we use).
