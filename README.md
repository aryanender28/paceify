# Paceify

**Find your pace.** Paceify is a personal task planner built around *daily capacity*: how much time you really have today, how much work you've planned, and how much room is left.

This is a monorepo with two independent projects:

```
paceify/
  backend/   Node.js + Express + MongoDB (Mongoose) REST API, JWT auth
  mobile/    Flutter (Material 3) app, Provider state management
```

## Try it

* **Android app:** download `app-release.apk` from the [latest release](https://github.com/aryanender28/paceify/releases/latest) and install it (allow "Install unknown apps" for your browser or file manager when Android asks). It's already connected to the live API, so just create an account in the app. There's no shared demo login.
* **Live API:** `https://paceify-vtj0.onrender.com/api` (health check: [`/api/health`](https://paceify-vtj0.onrender.com/api/health)).

The API runs on Render's free tier, which sleeps after about 15 minutes without traffic. The first request after that can take up to a minute, so if the app says the server took too long, wait a moment and try again. Opening the health check link first wakes it up.

## Requirements

| Tool | Version |
| --- | --- |
| Node.js | 22.9 or newer (built and tested on 26.13) |
| MongoDB | Local 6+ **or** a free MongoDB Atlas cluster |
| Flutter | 3.27 or newer (Dart 3.6+) |

---

## Backend

### 1. Install

```bash
cd backend
npm install
```

npm 11 may warn that `bcrypt` and `mongodb-memory-server` have install scripts that weren't run. That's fine: bcrypt loads its bundled prebuilt binary, and the in-memory MongoDB downloads itself the first time the tests run.

### 2. Configure

```bash
cp .env.example .env
```

Edit `.env`:

| Variable | Purpose |
| --- | --- |
| `PORT` | API port (default `4000`) |
| `MONGODB_URI` | MongoDB connection string |
| `JWT_SECRET` | Long random string used to sign tokens. Generate one with `node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"` |
| `JWT_EXPIRES_IN` | Token lifetime, e.g. `7d` |
| `CORS_ORIGIN` | Allowed browser origin (only matters for Flutter web) |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS`, `MAIL_FROM` | Outgoing email for password reset codes (see below). `SMTP_SECURE` is optional: port 465 uses TLS by default |
| `MAIL_TRANSPORT` | Set to `console` in local development to print emails to the server log instead of sending them. Ignored when `NODE_ENV=production` |

`.env` is git-ignored. Never commit it.

#### Email for password reset

Forgot password emails a one-time code, so the backend needs an SMTP account. Any provider works (Gmail, Outlook, Brevo, Mailgun, SendGrid SMTP). For Gmail:

1. Turn on 2-Step Verification for the Google account.
2. Create an App Password (Google Account → Security → App passwords).
3. Add to `.env`:

```
SMTP_HOST=smtp.gmail.com
SMTP_PORT=465
SMTP_USER=you@gmail.com
SMTP_PASS=the-16-character-app-password
MAIL_FROM=Paceify <you@gmail.com>
```

Without SMTP settings the API still answers reset requests, but no email is sent and the server logs `Password reset email failed: Email is not configured`. For local testing only, `MAIL_TRANSPORT=console` prints the email, code included, to the server console.

### 3. MongoDB

**Option A: MongoDB Atlas (no install)**

1. Create a free account at <https://www.mongodb.com/cloud/atlas> and create a free **M0** cluster.
2. **Database Access** → *Add New Database User* → username/password authentication. Save the password.
3. **Network Access** → *Add IP Address* → *Add Current IP Address* (or `0.0.0.0/0` for development only).
4. **Database** → *Connect* → *Drivers* → copy the `mongodb+srv://...` string.
5. Put it in `.env` with the database name `paceify` added after the host:
   ```
   MONGODB_URI=mongodb+srv://<user>:<password>@<cluster>.mongodb.net/paceify?retryWrites=true&w=majority
   ```
   URL-encode special characters in the password (`@` → `%40`, `#` → `%23`, etc.).

**Option B: Local MongoDB**

Install MongoDB Community Server (<https://www.mongodb.com/try/download/community>), make sure the service is running, and use:

```
MONGODB_URI=mongodb://127.0.0.1:27017/paceify
```

### 4. Run

```bash
npm run dev     # restarts on file changes
npm start       # production-style
```

Check it: `curl http://localhost:4000/api/health`

### 5. Test

```bash
npm test
```

The tests start a throwaway in-memory MongoDB (no setup or Atlas needed). They exercise every endpoint, including cross-user access attempts.

---

## API

Base URL: `https://paceify-vtj0.onrender.com/api` (live) or `http://localhost:4000/api` (local). All bodies are JSON.

**Responses**

```jsonc
// success
{ "success": true, "data": { ... } }            // lists also include "count"
// error
{ "success": false, "message": "Validation failed", "errors": { "title": "Title is required" } }
```

Status codes: `200` OK · `201` created · `400` validation / bad id · `401` not authenticated · `404` not found (also returned for another user's task) · `409` email already in use · `500` server error.

Protected routes need `Authorization: Bearer <token>`.

### Auth

| Method | Path | Body | Notes |
| --- | --- | --- | --- |
| POST | `/auth/register` | `{ name, email, password }` | Password 8 to 72 chars. Returns `{ user, token }` |
| POST | `/auth/login` | `{ email, password }` | Returns `{ user, token }` |
| GET | `/auth/me` | | Current user |
| POST | `/auth/forgot-password` | `{ email }` | Emails an 8-character reset code. Always answers `200` with the same message, whether or not the account exists |
| POST | `/auth/reset-password` | `{ email, code, password }` | Sets a new password with a valid code. Signs out every existing session |

**Logout** is client-side: JWTs are stateless, so the app deletes its stored token. Changing the password revokes **every** existing token for that user.

### Tasks (all protected)

| Method | Path | Body / query |
| --- | --- | --- |
| GET | `/tasks` | Query filters, see below |
| POST | `/tasks` | Task fields |
| GET | `/tasks/:id` | |
| PUT | `/tasks/:id` | Any subset of task fields (partial update) |
| PATCH | `/tasks/:id/complete` | `{ "completed": true }` completes (default), `{ "completed": false }` reopens |
| DELETE | `/tasks/:id` | |

**Task fields**

| Field | Type | Default |
| --- | --- | --- |
| `title` | string, required, max 200 | |
| `description` | string, max 2000 | `""` |
| `priority` | `low` / `medium` / `high` | `medium` |
| `dueDate` | ISO 8601 date-time **with timezone**, or `null` | `null` |
| `dueTime` | `"HH:mm"` (24h) or `null` | `null` |
| `estimatedMinutes` | integer 0 to 1440 | `30` |
| `category` | string, max 50 | `General` |
| `status` | `pending` / `completed` | `pending` |

Server-managed: `id`, `user`, `completedAt`, `createdAt`, `updatedAt`. Any `user` sent by the client is ignored.

**List filters** (`GET /tasks`, all optional and combinable)

| Query | Values |
| --- | --- |
| `status` | `pending`, `completed`, `overdue` (pending and due in the past), `upcoming` (pending and due in the future) |
| `priority` | `low`, `medium`, `high` |
| `category` | exact match, case-insensitive |
| `q` | text search in title, description and category |
| `from`, `to` | ISO 8601 date-times; due date within the range (inclusive) |

Results are sorted by due date.

### Users (protected)

| Method | Path | Body |
| --- | --- | --- |
| PUT | `/users/profile` | Any of `{ name, email, dailyCapacityMinutes }` |
| PUT | `/users/password` | `{ currentPassword, newPassword }`. Returns a new `token`; old tokens stop working |

### Health

`GET /health` → `{ status: "ok", database: "connected", time }`

### Dates and timezones

* The server stores and returns **UTC** (`2026-12-20T09:30:00.000Z`).
* Clients must send date-times with an explicit timezone (`Z` or `+05:30`). Strings without one, and impossible dates like Feb 31, are rejected.
* `dueDate` is the due moment. The app combines the picked day and `dueTime` in the device's timezone, converts to UTC, and sends both. With no time, it sends the end of that local day.
* To fetch "today", the app sends `from`/`to` set to its local midnight-to-midnight range, converted to UTC.

### Security

* Passwords are hashed with bcrypt (12 rounds) and never returned.
* The task owner always comes from the verified JWT. Every task query filters on **both** the task id and the authenticated user id, so another user's task returns `404`, the same as a missing one.
* Ownership can't be changed (whitelisted fields, and `user` is immutable in the schema).
* Ids are validated before they reach the database. Query values must be single strings, which blocks operator injection.
* Secrets come from environment variables only.
* Password reset codes are random (`crypto.randomInt`), single-use, expire after 15 minutes and stop working after 5 wrong guesses (counted atomically). Only an HMAC of the code, keyed with `JWT_SECRET` and bound to the user, is stored. At most one code a minute is sent per account, and responses never reveal whether an email is registered.

---

## Mobile (Flutter)

The app code lives in `mobile/lib`.

```bash
cd mobile
flutter pub get
flutter test
```

### Run

Start the backend first, then:

```bash
# Android emulator (reaches your computer at 10.0.2.2, the default)
flutter run

# iOS simulator, desktop or web
flutter run --dart-define=API_BASE_URL=http://localhost:4000/api

# Physical device on the same Wi-Fi (use your computer's LAN IP)
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:4000/api
```

### Release build (live API)

The API address is set at build time; it is not stored in the source code. Include the `/api` suffix:

```bash
cd mobile
flutter build apk --release --dart-define=API_BASE_URL=https://paceify-vtj0.onrender.com/api
```

The APK is written to `mobile/build/app/outputs/flutter-apk/app-release.apk`. It's signed with the debug key, which is fine for installing directly but not for the Play Store.

### Structure

```
lib/
  core/
    constants/   API base URL and timeouts
    theme/       Colors and Material 3 theme (ivory, charcoal, cobalt)
    network/     ApiClient: JSON over HTTP, bearer token, ApiException
    utils/       UTC/local date helpers, duration formatting
  models/        User, Task
  services/      AuthService (auth and profile), TaskService, TokenStorage (secure storage)
  providers/     AuthProvider: session state
  screens/       auth, today, planner, activity, task, profile, and the HomeShell nav
  widgets/       PrimaryButton, AppTextField, EmptyState
  main.dart      Providers, theme, AuthGate
```

**Milestone 1 (this one):** theme, navigation, API layer, sign in / sign up / log out with a persisted session.
**Milestone 2:** Today capacity dashboard, Planner, Activity, task create/edit/detail, profile editing.
