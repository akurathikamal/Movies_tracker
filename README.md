# Movies Tracker (`flutter beng` + Web Directory)

A personal tracker for **theatres, auditorium screens, temples, food places, and beautiful places across 10 major Indian metropolitan cities** — featuring an offline-first **Flutter Android app (`flutter beng`)** with automatic **Firebase Cloud Firestore** sync and a lightweight **Bengaluru static website**.

---

## What’s Inside

| Path | Description |
| --- | --- |
| [`flutter_beng/`](flutter_beng/) | Cross-platform **Flutter app (`flutter beng`)** — 324 curated places across 10 metro cities, screen-level ticking, Visit Diary, **Money Spent (₹)** tracking, **Yearly Home Dashboard**, Google Maps Pin & Directions, local SQLite v3 + Firebase Cloud Firestore auto-sync |
| [`index.html`](index.html), [`styles.css`](styles.css), [`data.js`](data.js), [`app.js`](app.js) | Standalone zero-dependency **Bengaluru Cinema Tracker website** — 91 theatres & 266 screens with `localStorage` persistence, Watch Diary & JSON backup |

---

## Key Features (`flutter beng` App)

- **324 Curated Places Across 10 Metro Cities:** Bengaluru, Hyderabad, Chennai, Mumbai, Delhi NCR, Kolkata, Pune, Kochi, Ahmedabad, and Jaipur.
  - **Theatres (133):** All **91 Bengaluru single-screen, twin & multiplex venues (266 screens)** + iconic theatres across the other 9 cities.
  - **Temples (65)**, **Food Places (62)**, and **Beautiful Places (64)**.
- **2 Top Filter Dropdowns:** Filter instantly by **City** and **Category** on both the **Directory** and **Visit Diary** tabs.
- **Screen-Level Ticking:** Single-screen halls tick directly; multiplexes expand to tick exact auditoriums (IMAX, 4DX, MX4D, ScreenX, ICE, P[XL], Dolby Cinema, Onyx LED, Gold Class, Luxe, Insignia, PCX, EPIQ, etc.).
- **Money Spent (₹) & Yearly Dashboard:**
  - Log **Amount Spent (₹)** (with quick chips `₹150`–`₹1000`), **Date Visited**, **For What / Reason**, **Rating (1–5)**, and **Notes / With Whom**.
  - Home Screen **Dashboard** with Year selector (`2026`, previous years, `All Time`) showing **Total Spent (₹)** (*Movies vs Other*), **Movies Watched + Avg ₹/movie**, **Theatres Visited**, **Screens Ticked**, and **Category Breakdown**.
- **Free Google Maps Integration:** One-tap **Maps Pin** and **Turn-by-Turn Directions** on every place (zero API key needed).
- **Offline-First Permanent Storage:**
  - Saves immediately to **local SQLite (`flutter_beng.db`, schema v3)** with zero internet.
  - Automatically queues and syncs changes to **Firebase Cloud Firestore (Spark free tier)** whenever internet is available.
  - **JSON Export / Import** backup for complete ownership.

---

## Quick Start

### 1. Run the Flutter App (`flutter beng`)
> Firebase client config (`.env` and `android/app/google-services.json`) is intentionally **gitignored**. Copy `flutter_beng/.env.example` → `flutter_beng/.env` and add your own Firebase project values (optional — the app runs 100% offline in SQLite without it).

```bash
cd flutter_beng
flutter pub get
flutter test
flutter run
```

**Build / Update APK without losing existing data:**
- First-time setup & build: `./flutter_beng/build_apk.sh`
- Future lossless in-place updates (auto-bumps `versionCode` in `pubspec.yaml`, keeps same `applicationId` & signing key):
  ```bash
  ./flutter_beng/update_apk.sh
  ```
- Install the generated `flutter-beng.apk` **on top** of the existing app (do **not** uninstall) to keep all local SQLite ticks and logs intact.

### 2. Open the Bengaluru Cinema Website
Open [`index.html`](index.html) directly in any browser, or run a local server:
```bash
python3 -m http.server 8000
```
Then visit `http://localhost:8000`.

---

## Security & Ignored Files
Both [`.gitignore`](.gitignore) and [`flutter_beng/.gitignore`](flutter_beng/.gitignore) exclude:
- `.env`
- `android/app/google-services.json`
- `ios/Runner/GoogleService-Info.plist`
- `lib/firebase_options.dart`
- `*.jks`, `*.keystore`, `android/key.properties`
- `*.apk`, `*.aab`, `build/`, `.dart_tool/`

Firebase Firestore security rules live in [`flutter_beng/firestore.rules`](flutter_beng/firestore.rules) so each signed-in user can only access their own data (`/users/{userId}/...`).
