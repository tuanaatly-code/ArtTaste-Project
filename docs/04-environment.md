# Environment Setup

## Current machine

Verified on 16 November 2026:

- Windows 11, AMD64.
- Java 21.0.8.
- Git, Node.js 24.x, npm 11.9.0, Python 3.11.9/3.14, `uv`.
- Flutter 3.50.0 stable (Dart 3.14.0).
- Android SDK 36.0.0, build-tools 35.0.0 and 36.0.0, platforms 34/35/36, platform-tools 37.0.3.
- Android NDK 28.2.13676358 and CMake 3.22.1.
- Local Firebase CLI 15.36.0.
- No Android emulator or physical device is currently connected.
- iOS cannot be built on Windows.

## Local SDK layout

All SDKs are installed inside the repository so the project is self-contained:

```text
arttaste/
  tools/
    flutter/            Flutter SDK 3.50.0
    android-sdk/        Android SDK
    cache/              downloaded archives (not committed)
    config/             Firebase CLI config (not committed)
    appdata/            Dart/Flutter app data (not committed)
    pub-cache/          Dart package cache (not committed)
    gradle/             Gradle cache (not committed)
    uv-cache/           uv package cache (not committed)
    tmp/                temporary files (not committed)
```

`tools/` subdirectories are ignored by git. The repository itself stores only source and configuration.

## Activate the environment

```powershell
.\scripts\dev.cmd
flutter doctor -v
```

`dev.cmd` opens a PowerShell session with a process-scoped execution policy, so it does not change the machine-wide policy. If you prefer the `.ps1` directly:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\scripts\dev.ps1
```

The script sets these only for the current PowerShell session:

- `FLUTTER_ROOT`
- `ANDROID_HOME` and `ANDROID_SDK_ROOT`
- `XDG_CONFIG_HOME`
- `APPDATA`
- `PUB_CACHE`
- `TEMP` and `TMP`
- `GRADLE_USER_HOME`
- `UV_CACHE_DIR`
- `PATH`

It does not modify system environment variables.

## Recommendation backend configuration

The authenticated backend uses backend-only Firebase Admin credentials. Do not
put credentials in Flutter, Flutter configuration, or Git.

Local values belong in `services/recommendation/.env` (copy `.env.example`):

```text
ARTTASTE_FIREBASE_PROJECT_ID=arttaste-5f8bc
ARTTASTE_ENABLE_PREVIEW=false
```

Then set `GOOGLE_APPLICATION_CREDENTIALS` to a service-account JSON file stored
outside the repository. Cloud Run should use its attached service account
through Application Default Credentials instead of a committed key file.

For tests, authentication and repositories are injected/faked; no production
Firebase connection is required. The unauthenticated preview is disabled by
default; production configuration rejects enabling it.

### Local Emulator mode

Backend Emulator mode is explicit and development/test-only:

```text
ARTTASTE_ENVIRONMENT=test
ARTTASTE_FIREBASE_PROJECT_ID=demo-arttaste
ARTTASTE_FIREBASE_EMULATOR_MODE=true
ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST=127.0.0.1:9099
ARTTASTE_FIRESTORE_EMULATOR_HOST=127.0.0.1:8080
ARTTASTE_ENABLE_PREVIEW=true
```

The backend rejects `production`/`prod`, non-loopback hosts, a non-demo project,
or missing emulator hosts. Emulator mode uses `AnonymousCredentials`, never ADC.
Auth Emulator `check_revoked` follows the emulator user record rather than
production revocation infrastructure.

Flutter Emulator mode is enabled only with an explicit Dart define:

```powershell
flutter run `
  --dart-define=USE_FIREBASE_EMULATOR=true `
  --dart-define=FIREBASE_EMULATOR_HOST=10.0.2.2 `
  --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`10.0.2.2` is the Android Emulator host. For a physical Android device, pass the
computer's LAN IP as `FIREBASE_EMULATOR_HOST`. For the iOS simulator, pass
`127.0.0.1`. When the flag is enabled, Flutter initializes the dedicated
`demo-arttaste` Firebase project instead of the production project, so Auth
Emulator audience and Firestore data match the backend. Emulator mode throws in
release builds instead of silently connecting to local endpoints.

## Verified versions

| Tool | Verified version |
|---|---|
| Flutter | 3.50.0 stable |
| Dart | 3.14.0 |
| Java | 21.0.8 |
| Android SDK platform | 36 |
| Android build-tools | 35.0.0, 36.0.0 |
| Android platform-tools | 37.0.3 |
| Firebase CLI | 15.36.0 |

## Flutter doctor status

`flutter doctor -v` reports:

- Flutter: OK.
- Windows: OK.
- Android toolchain: OK after accepting the standard Android SDK licenses.
- Chrome: OK.
- Visual Studio: OK.
- Connected devices: Windows, Chrome, Edge. No Android device or emulator.
- Network resources: OK.

`flutter doctor` summary: **No issues found**.

The Android license acceptance was performed with `flutter doctor --android-licenses`. This is a standard local SDK setup step.

## Android build

The first build downloads Gradle and other dependencies. This can take several minutes. The debug build command is:

```powershell
cd app
flutter build apk --debug
```

The expected output is `build\app\outputs\flutter-apk\app-debug.apk`.

Verified debug build:

- Package: `com.arttaste.arttaste`
- Label: `ArtTaste`
- Minimum SDK: 24
- Target SDK: 36
- INTERNET permission present
- Size: approximately 162 MB (debug symbols included)

### NDK note

Flutter 3.50 requires Android NDK `28.2.13676358`. The Gradle/sdkmanager download path did not work reliably in this sandbox, so the NDK is installed manually from the verified Google archive:

```text
tools/android-sdk/ndk/28.2.13676358
```

The archive SHA-1 is compared before extraction. Gradle uses the local `GRADLE_USER_HOME` under `tools/gradle`.

To run on a device:

1. Connect an Android phone with USB debugging enabled, or create an emulator.
2. Confirm `adb devices` lists it.
3. Run `flutter run` from `app/`.
4. The default API URL for an Android emulator is `http://10.0.2.2:8000`.

## Verified Android device

On 17 November 2026, `adb devices -l` detected an authorized physical device:

- Serial: `595xjjs4obwgugtc`
- Model: `24117RN76O`
- Manufacturer: Xiaomi
- Android: 16
- SDK: 36
- ABI: `arm64-v8a`
- Screen: 1080 × 2400
- Status: `device` (authorized)

No app was installed or modified during the connection check. The debug APK is
ready at `app/build/app/outputs/flutter-apk/app-debug.apk` for the next phase.

## Firebase CLI

Firebase CLI is installed locally in `node_modules`; no global install is used.

```powershell
npx firebase --version
npx firebase login
```

The local Firebase CLI writes configuration under `tools/config`, not the user profile, via `XDG_CONFIG_HOME`.

## Firebase project status

Firebase project: `arttaste-5f8bc` (EUR3 Firestore multi-region; do not change).

Completed locally:

- Firebase CLI authenticated.
- Android app registered: `com.arttaste.arttaste`.
- iOS app registered: `com.arttaste.arttaste`.
- FlutterFire CLI 1.5.0 installed.
- `flutterfire configure --project=arttaste-5f8bc --platforms=android,ios` completed.
- `app/android/app/google-services.json` and
  `app/ios/Runner/GoogleService-Info.plist` are present locally.
- `app/lib/firebase_options.dart` and `app/firebase.json` are generated locally.
- Android Gradle uses `com.google.gms.google-services` 4.3.15.
- Firebase is initialized in `app/lib/main.dart` with
  `DefaultFirebaseOptions.currentPlatform`.

These client/project configuration files are currently ignored by `.gitignore`:

- `app/lib/firebase_options.dart`
- `app/firebase.json`
- `app/android/app/google-services.json`
- `app/ios/Runner/GoogleService-Info.plist`
- `firebase/.firebaserc`

They are client/project configuration, not Admin credentials. Git tracking can
be decided separately. Never commit a service-account private key.

Expected identifiers:

- Android application ID: `com.arttaste.arttaste`
- iOS bundle identifier: `com.arttaste.arttaste`

The first Step 1 debug APK build passed. Physical installation was blocked by
the Xiaomi device with `INSTALL_FAILED_USER_RESTRICTED: Install canceled by
user`; enable "Install via USB" and accept the on-device install prompt before
retrying.

On Windows, `flutterfire configure` can generate Android and iOS configuration, but the iOS build still requires macOS/Xcode.

## Data source status

- Met object API: reachable; object endpoint returns JSON.
- Met search `/public/collection/v1/search`: retired on 1 October 2026 (`HTTP 410`). Use `/public/collection/v1.1/search` or the Open Access CSV.
- Art Institute of Chicago API: returned `HTTP 403` through the available fetch path. Verify from the local network before relying on it.
- Phase 1 final dataset: 120 records validated; see [Phase 1 final dataset report](11-phase-1-120-dataset-report.md).

## Troubleshooting

- **PowerShell script execution is disabled:** use `.\scripts\dev.cmd`, or run `Set-ExecutionPolicy -Scope Process Bypass` before `.\scripts\dev.ps1`.
- **`flutter` cannot write telemetry/pub caches:** activate `scripts\dev.ps1`; it redirects caches into `tools/`.
- **Flutter cannot find the Android SDK:** confirm `ANDROID_HOME` and `ANDROID_SDK_ROOT` point to `tools\android-sdk`.
- **No Android device:** connect a phone with USB debugging enabled and accept the authorization prompt; check `adb devices`.
- **iOS build fails on Windows:** expected; use macOS/Xcode.
