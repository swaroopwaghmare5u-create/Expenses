# Paisa Lite (Samsung Galaxy F15 5G Edition)

Ultra-lightweight, 100% free, zero-telemetry, 0%-background-drain personal finance app implementing Paisa's Clean Architecture + all 16 daily-usage power features.

## Highlights
- **Zero Subscriptions / Zero Paywalls**: Every feature unlocked unconditionally.
- **Zero Tracking**: No Firebase Analytics, no Crashlytics, no Sentry, no ads.
- **0% Background Battery Drain**: Event-driven SQLite WAL streams (`DatabaseService.changes`), zero polling timers, OS-dispatched notifications (`flutter_local_notifications` inexact alarms + `BankNotificationListener`), and `Isolate.run` analytics.
- **90Hz sAMOLED Optimization**: True `#000000` AMOLED Black theme (`AppThemeSurfaceMode.amoledBlack`), `RepaintBoundary`-isolated `CustomPainter` charts/heatmaps, and `Reduce Motion` toggle.

## Option 1: GitHub Actions Cloud Build (Recommended — No Local SDK Required)
1. Initialize git inside `paisa_app` and push to a GitHub repository (`main` or `master` branch):
   ```bash
   cd paisa_app
   git init
   git add .
   git commit -m "Initial Paisa Lite app"
   git branch -M main
   git remote add origin https://github.com/<your-username>/<your-repo>.git
   git push -u origin main
   ```
2. Open your repo on GitHub -> **Actions** tab -> **Build Paisa Lite APK (Samsung Galaxy F15 5G)** -> download **`paisa-lite-arm64-apk`** (`app-arm64-v8a-release.apk`) directly on your phone.

## Option 2: Local Build (on a machine with Flutter SDK >= 3.22 & Android SDK)
```bash
cd paisa_app
flutter create --platforms=android --org com.paisa --project-name lite .
python3 scripts/configure_android.py
flutter pub get
flutter test
flutter build apk --release --target-platform android-arm64 --split-per-abi
```
