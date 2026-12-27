# SPDX-License-Identifier: GPL-3.0-only
import os
import secrets

SECRET_KEY = secrets.token_urlsafe(48)  # New process invalidates sessions.
ALLOWED_HOSTS = ["127.0.0.1"]
ROOT_URLCONF = "cms.urls"
if "R27_PG_SOCKET" in os.environ:
    from .local_postgres import database
    DATABASES = {"default": database()}
else:
    DATABASES = {"default": {"ENGINE": "django.db.backends.sqlite3",
                             "NAME": os.getenv("R27_DB", "local.sqlite3")}}
INSTALLED_APPS = [
    "django.contrib.admin", "django.contrib.auth", "django.contrib.contenttypes",
    "django.contrib.sessions", "django.contrib.messages", "django.contrib.staticfiles", "cms",
]
MIDDLEWARE = [
    "django.middleware.security.SecurityMiddleware",
    "django.contrib.sessions.middleware.SessionMiddleware",
    "django.middleware.csrf.CsrfViewMiddleware",
    "django.contrib.auth.middleware.AuthenticationMiddleware",
    "django.contrib.messages.middleware.MessageMiddleware",
    "django.middleware.clickjacking.XFrameOptionsMiddleware",
]
TEMPLATES = [{"BACKEND": "django.template.backends.django.DjangoTemplates",
              "APP_DIRS": True, "OPTIONS": {"context_processors": [
                  "django.template.context_processors.request",
                  "django.contrib.auth.context_processors.auth",
                  "django.contrib.messages.context_processors.messages",
              ]}}]
STATIC_URL = "/static/"
LANGUAGE_CODE = "ar"
TIME_ZONE = "UTC"
SESSION_COOKIE_NAME = "r27session"
CSRF_COOKIE_NAME = "r27csrf"
LOGIN_REDIRECT_URL = "/manifest.json"
DEFAULT_AUTO_FIELD = "django.db.models.BigAutoField"
