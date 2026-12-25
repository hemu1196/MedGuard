# MEDGUARD — Healthcare & Emergency Assistance App

A cross-platform Flutter and Node.js application combining emergency assistance, nearby hospital discovery, medication reminders, doctor appointments, a GridFS-backed medical document vault, and Gemini 1.5 Flash health guidance.

**Links:** [Live Web App](https://medguard-bice.vercel.app/) · [Source Code](https://github.com/hemu1196/MedGuard) · [Docs Index](docs/)

---

## Overview

Patients often juggle separate tools for medication reminders, lab reports, nearby hospital lookups, and appointment records. MEDGUARD brings these workflows into a single Flutter client (web and Android) connected to a Node.js/Express REST API and MongoDB Atlas. Medical documents are persisted via GridFS with JWT ownership checks, hospital lookups are cached behind an Express proxy over OpenStreetMap/Overpass, and an AI assistant routes user questions with explicit emergency escalation prompts rather than diagnosing conditions.

## Core Features

**Implemented**
- **Responsive Flutter UI (Web & Android):** Dark-teal dashboard with adaptive mobile bottom navigation and collapsible web sidebar.
- **Ask MEDGUARD AI (Gemini 1.5 Flash):** Intent-based routing (`greeting`, `education`, `medicine`, `symptom`, `emergency`) with 108/112 escalation prompts for urgent symptom descriptions.
- **Hospital Discovery & Maps:** OpenStreetMap / Overpass lookup within 5 km, cached by the Express backend (15-minute TTL) with failover endpoints and system dialer handoff.
- **Health Vault (MongoDB Atlas GridFS):** Upload, list, download, and delete PDF medical records with JWT ownership checks and native sharing (`share_plus`).
- **Medicines & Local Notifications:** Exact local reminder scheduling (`flutter_local_notifications`), custom alert channel, and inventory decrement when doses are logged.
- **Appointments & PDF Slips:** Upcoming/history appointment tracking with generated PDF receipts.
- **Health Metrics:** Water intake tracker with daily reset and BMI calculator.

**Planned**
- Publish compiled Android APK/AAB artifacts via GitHub Releases (not committed to Git).
- Add a backend `.env.example` file and GitHub Actions workflow running `flutter test` and backend checks.
- Upgrade backend hosting tier or keep-alive monitoring to avoid free-tier cold-start timeouts.

## Technology Stack

| Layer | Technology | Purpose |
|---|---|---|
| Client | Flutter 3.x, Dart 3.x, Provider, Material 3 | Cross-platform web and Android app |
| Maps & Location | `flutter_map`, `latlong2`, `geolocator`, OpenStreetMap, Overpass API | Nearby hospital search and mapping |
| Local Alerts & Docs | `flutter_local_notifications`, `pdf`, `printing`, `share_plus` | Reminders, PDF receipts, sharing |
| Backend | Node.js 18+, Express 5.0+, CORS, Multer | REST API, caching proxy, file uploads |
| Database & Storage | MongoDB Atlas, Mongoose 8.9+, GridFS | Structured data and binary PDF storage |
| Auth & Crypto | JWT (`jsonwebtoken`), `bcryptjs` | Authentication and user-scoped access |
| AI Integration | Google Gemini API (primary `gemini-1.5-flash` with fallback model refs) | Intent-classified triage guidance |

## System Architecture

```mermaid
graph TD
    subgraph Client["Flutter Client (Web / Android)"]
        UI["Material 3 UI"]
        AuthProv["AuthProvider (JWT)"]
        Repo["HospitalRepository"]
        Notif["NotificationService (Local Alarms)"]
    end

    subgraph API["Node.js / Express Backend (Render)"]
        Gateway["Express API (Helmet, CORS, JWT)"]
        HospCache["Hospital Controller (15-min TTL Cache)"]
        AI["Gemini Triage Controller"]
        GridFS["GridFS Streaming Engine"]
    end

    subgraph External["Storage & External APIs"]
        Atlas[("MongoDB Atlas")]
        Gemini["Google Gemini API"]
        OSM["OpenStreetMap / Overpass"]
    end

    UI --> AuthProv
    UI --> Repo
    UI --> Notif
    AuthProv -->|"HTTPS / JWT"| Gateway
    Repo -->|"/api/hospitals/nearby"| HospCache
    UI -->|"/api/vault"| GridFS
    UI -->|"/api/assistant/chat"| AI
    Gateway --> Atlas
    HospCache --> OSM
    AI --> Gemini
    GridFS --> Atlas
```

## Screenshot

![MEDGUARD dashboard screenshot](docs/screenshots/medguard-dashboard.png)
*MEDGUARD dashboard interface. Additional recommended captures: Health Vault PDF viewer, Nearby Hospitals map view, and Ask MEDGUARD AI triage flow.*

## Getting Started

### Prerequisites
- Flutter SDK 3.22+
- Node.js 18+ and npm
- MongoDB Atlas cluster & Google Gemini API key (for running your own backend instance)

### Flutter Client
```bash
git clone https://github.com/hemu1196/MedGuard.git
cd MedGuard
flutter pub get
flutter analyze
flutter test
flutter run --dart-define=API_BASE_URL=https://medguard-cqmw.onrender.com
```

### Local Backend (Optional)
```bash
cd backend
npm ci
cp .env.example .env
# Populate MONGODB_USERNAME, MONGODB_PASSWORD, MONGODB_HOST, DB_NAME,
# JWT_SECRET, JWT_EXPIRES_IN, and GEMINI_API_KEY in backend/.env.
npm start
```

### Build Release Targets Locally
```bash
flutter build web --release --dart-define=API_BASE_URL=https://medguard-cqmw.onrender.com
flutter build apk --release --dart-define=API_BASE_URL=https://medguard-cqmw.onrender.com
flutter build appbundle --release --dart-define=API_BASE_URL=https://medguard-cqmw.onrender.com
```
*Note: Pre-built `.apk` and `.aab` binaries are excluded from Git tracking; build them locally or attach them to GitHub Releases.*

## API Overview

Core routes exposed by `backend/`:
- Public: `GET /api/health`, `POST /api/auth/register`, `POST /api/auth/login`, `GET /api/hospitals/nearby`
- JWT-protected: `/api/user/profile`, `/api/user/avatar`, `/api/medicines`, `/api/vault`, `/api/appointments`, `/api/assistant/chat`, `/api/metrics/water/log`, `/api/metrics/bmi/calculate`

## Testing

- **Flutter client:** `test/` contains **22 Dart test files** (`164` `test()`/`testWidgets()` cases) covering auth config, AI intent classification, appointments, BMI/water metrics, Health Vault, hospital maps, medicine CRUD/notifications, profile sync, and responsive web layouts. Run `flutter test`.
- **Backend scripts:** `backend/scripts/` includes database, profile API, auth, login, and GridFS vault verification scripts.
- *Note: Tests were not re-executed inside this documentation audit environment (Flutter packages / live Atlas cluster required).*

## Security Notes & Limitations

- **`backend/config/database.js`** constructs the MongoDB Atlas URI strictly from environment variables and redacts credentials in error logs.
- **Firebase client config files** (`android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`) are tracked in Git as standard mobile config identifiers; ensure API key restrictions are enabled in Google Cloud / Firebase Console.
- **CI workflow:** `.github/workflows/ci.yml` runs `flutter analyze`, `flutter test`, and backend syntax checks (`node --check`).
- **Gemini model config:** Source files reference `gemini-1.5-flash` alongside fallback strings (`gemini-1.5-pro`, `gemini-2.0-flash`, `gemini-pro`); consider consolidating to one `GEMINI_MODEL` env var.
- **Render free-tier cold starts:** `https://medguard-cqmw.onrender.com/api/health` timed out (>15 s) during the December 2026 audit check, which may affect initial API requests when the service is sleeping.
- **AI assistant disclaimer:** Gemini responses provide general informational guidance and emergency prompts only; they are not medical diagnoses.

## Detailed Docs Index

Existing coursework audit and verification snapshots are in [`docs/`](docs/) *(evaluation-day project documentation, not independent third-party penetration tests)*:
- [Complete Source Code Audit](docs/MEDGUARD_COMPLETE_AUDIT.md)
- [Feature Test Matrix](docs/MEDGUARD_FEATURE_TEST_MATRIX.md)
- [Bug Fix & Remediation Report](docs/MEDGUARD_BUG_FIX_REPORT.md)
- [Backend & Database Verification](docs/MEDGUARD_BACKEND_DATABASE_VERIFICATION.md)
- [Security Test Results](docs/MEDGUARD_SECURITY_TEST_RESULTS.md)
- [Android & Web Report](docs/MEDGUARD_ANDROID_WEB_TEST_RESULTS.md)
- [APK/AAB Release Report](docs/MEDGUARD_APK_AAB_RELEASE_REPORT.md)

## Author

**Hemachandra Pinjala** ([@hemu1196](https://github.com/hemu1196))

## License

Licensed under the MIT License. See [LICENSE](LICENSE).
