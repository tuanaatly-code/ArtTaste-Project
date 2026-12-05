# Phase 0 Status

**Status: complete — 16 November 2026.**

The only unverified items are those that require a connected Android device, a macOS/Xcode machine, or a Firebase project ID.

## Completed

### Environment

- Flutter 3.50.0 stable installed under `tools/flutter`.
- Dart 3.14.0 bundled and verified.
- Android SDK 36 installed under `tools/android-sdk`.
- Android platforms 34, 35, and 36 installed.
- Build-tools 35.0.0 and 36.0.0 installed.
- Platform-tools 37.0.3 installed; `adb` works.
- Android NDK 28.2.13676358 installed manually after the sdkmanager download path failed.
- CMake 3.22.1 installed by the Android build.
- Android SDK licenses accepted.
- Java 21.0.8 detected.
- Local Firebase CLI 15.36.0 installed with npm.
- Local caches isolated under `tools/` to avoid sandbox/user-profile write failures.

### Repository

- Git repository initialized under `arttaste/`.
- Monorepo structure created.
- `.gitignore` excludes SDKs, caches, secrets, generated build output, and Firebase config files.
- `scripts/dev.ps1` activates the local toolchain per shell.
- Architecture, data model, dataset, API, iOS, and implementation documents created.
- Architecture decision records created.

### Flutter

- Cross-platform project generated with both `android/` and `ios/`.
- Android application ID: `com.arttaste.arttaste`.
- iOS bundle identifier: `com.arttaste.arttaste`.
- Dependencies added: Riverpod, go_router, Firebase Core/Auth/Firestore, HTTP, cached images, intl.
- Foundation screen created.
- Shared theme created.
- Compile-time API URL configuration created.
- Android INTERNET permission added.
- Debug-only cleartext HTTP allowed for local API development.
- iOS display name and local-network development settings added.
- `dart format` clean.
- `flutter analyze`: **No issues found**.
- Widget test: **passed**.
- Debug APK built successfully.

### Android build verification

- `flutter build apk --debug` completed successfully.
- APK: `app/build/app/outputs/flutter-apk/app-debug.apk` (162 MB debug build).
- Package: `com.arttaste.arttaste`.
- Application label: `ArtTaste`.
- Minimum SDK: 24.
- Target SDK: 36.
- INTERNET permission present.
- `flutter doctor`: **No issues found**.

### Recommendation service

- FastAPI skeleton with `GET /health`.
- Pydantic settings.
- Python virtual environment created.
- Dependencies installed with `uv`.
- `pytest`: **1 passed**.
- Starlette test client warning resolved by using `httpx2`.

## Pending verification

- No Android emulator or physical device is connected yet; the APK has not been launched on a device.
- iOS build cannot be verified on Windows.
- Firebase project configuration is pending the project ID and authentication choice.

## Known issues

- The PowerShell sandbox blocks Flutter/Dart child processes and user-profile cache writes. All Flutter/Android commands in this environment must use the local `scripts/dev.ps1` environment and escalated process access.
- `npm install` required wider access because npm spawns lifecycle scripts; the local Firebase CLI was verified afterward.
- The Art Institute of Chicago API returned HTTP 403 through the available fetch path.
- The Met search v1 endpoint is retired; use v1.1 or the Open Access CSV.
- No Android device is available for `flutter run` yet.

## Next step

Phase 1: build the 120-artwork dataset pipeline and validate the first accepted records. Do not start UI features until the dataset contract is proven.
