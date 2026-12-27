# flutter beng — Bengaluru Cinema Tracker App

A cross-platform Flutter app named **`flutter beng`** to track every single-screen theatre, classic twin hall, multiplex, and auditorium screen in Bengaluru.

## How Permanent Storage Works (Local + Auto Cloud)
1. **Offline-first Local SQLite (`sqflite`):** Every tick, movie log, new theatre, and screen edit is saved **immediately** on your device with zero internet.
2. **Automatic Permanent Cloud Sync (`Firebase Cloud Firestore` — Spark Free Tier):** Whenever internet connectivity returns, queued local changes automatically upload to Firebase Cloud Firestore and pull back any updates from your other devices.
   - Free forever (no credit card required on Spark plan).
   - **Never pauses for inactivity** (unlike Supabase's 7-day pause policy).
   - 1 GiB storage, 50,000 reads/day, 20,000 writes/day.
3. **Personal JSON Backup:** Export/Import JSON anytime — **100% compatible** with the static website in `/home/kamal/movies/`.

## Included Data (324 Places Across 10 Indian Metro Cities)
Pre-seeded from `assets/data/india_places.json` on first launch (SQLite v2 migration automatically adds new cities/places to existing v1 installs without losing any saved ticks or movie logs):
- **Cities:** Bengaluru, Hyderabad, Chennai, Mumbai, Delhi NCR, Kolkata, Pune, Kochi, Ahmedabad, Jaipur.
- **Categories:**
  - **Theatres (133):** All **91 original Bengaluru theatres (266 screens)** preserved 100% + iconic theatres across the other 9 metro cities.
  - **Temples (65):** Famous heritage & sacred temples across all 10 cities.
  - **Food Places (62):** Legendary tiffin spots, biryani houses, Irani cafes, and street-food hubs.
  - **Beautiful Places (64):** Forts, palaces, beaches, lakes, parks, and viewpoints.
- **2 Top Dropdowns:** Filter instantly by **City** and **Category** on both the **Directory** and **Visit Diary** tabs.
- **Visit Logging:** Tick any place as **Visited** directly, or log **Date**, **For What / Reason** (movie title, darshan, food tried, trip/occasion), **Rating (1–5)**, and **Notes / With Whom**.

---

## Running & Building (on a machine with Flutter SDK installed)

> Note: Flutter SDK is not installed on the current machine, so generate the standard Gradle/Xcode/Web runner files once if needed with `flutter create . --project-name flutter_beng --org com.kamal` (keeping `lib/`, `assets/`, `pubspec.yaml`, and `test/`).

```bash
cd /home/kamal/movies/flutter_beng
flutter create . --project-name flutter_beng --org com.kamal
flutter pub get
flutter analyze
flutter test
flutter run
```

To build an Android APK:
```bash
flutter build apk --release
```

---

## Firebase Cloud Database Status

Your Firebase project (`flutter-beng`) is **already wired up** locally via:
- `.env` (loaded at startup with `flutter_dotenv`, gitignored)
- `android/app/google-services.json` (gitignored)
- `.env.example` (safe template)

Before running the app, make sure these one-time toggles are published in [Firebase Console](https://console.firebase.google.com/):
1. **Authentication → Sign-in method:** enable **Anonymous** and **Email/Password**.
2. **Firestore Database:** create database (Production mode, e.g., `asia-south1` Mumbai), paste [`firestore.rules`](firestore.rules) into **Rules**, and click **Publish**.

Once you build and run the app, the cloud icon in the top bar will show **Firebase Cloud Sync Active**, and you can link an Email/Password in the **Sync & Backup** tab so your data restores across reinstalls and new phones forever!
