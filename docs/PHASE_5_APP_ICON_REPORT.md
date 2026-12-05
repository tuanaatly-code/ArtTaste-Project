# ArtTaste Phase 5 — App Icon

**Date:** 3 December 2026  
**Status:** Supplied icon integrated; Android implemented and physically verified; iOS assets configured, not built on Windows  
**Scope:** Launcher icon only

---

## 1. Icon Design

The supplied artwork is used as the launcher icon master. It is a vintage abstract portal composition:

- Warm ivory rounded card.
- Deep ink arched portal.
- Orange sun.
- Ochre standing figure/form.
- Ruby-rose side form.
- Teal grounding shape.
- Subtle paper texture and grain.

The supplied PNG is used directly. The local build step only scales it for platform sizes; it does **not** invent or redraw the artwork. The icon has no text.

The dark portal and warm card provide strong contrast against both light and dark launcher backgrounds.

---

## 2. Source Asset

- [arttaste_icon_1254.png](arttaste/app/assets/branding/arttaste_icon_1254.png) — the supplied 1254 × 1254 master PNG.
- [arttaste_icon_1024.png](arttaste/app/assets/branding/arttaste_icon_1024.png) — derived 1024 × 1024 master/preview.
- [arttaste_icon_512.png](arttaste/app/assets/branding/arttaste_icon_512.png) — derived preview.
- [arttaste_foreground_432.png](arttaste/app/assets/branding/arttaste_foreground_432.png) — derived adaptive foreground.

The source assets are kept in `app/assets/branding/` and are intentionally **not** added to `pubspec.yaml` runtime assets.

The reproducible build helper is [generate_app_icon.py](arttaste/scripts/generate_app_icon.py). It reads the supplied master and writes platform sizes; it does not generate the design. No app dependency was added.

---

## 3. Implementation

### Android

Replaced all legacy launcher PNGs:

| Density | Size |
|---|---:|
| mdpi | 48 × 48 |
| hdpi | 72 × 72 |
| xhdpi | 96 × 96 |
| xxhdpi | 144 × 144 |
| xxxhdpi | 192 × 192 |

Generated all adaptive foregrounds from the supplied artwork:

| Density | Canvas |
|---|---:|
| mdpi | 108 × 108 |
| hdpi | 162 × 162 |
| xhdpi | 216 × 216 |
| xxhdpi | 324 × 324 |
| xxxhdpi | 432 × 432 |

The existing adaptive configuration is retained:

- `mipmap-anydpi-v26/ic_launcher.xml`
- `values/ic_launcher_background.xml`

The adaptive background is black to match the supplied PNG’s outer field, and the foreground is the full supplied artwork. Android launcher masks crop the outer black margin, leaving the ivory portal card as the visible icon.

Confirmed:

- Application label remains **ArtTaste**.
- Application ID remains `com.arttaste.arttaste`.
- Package/namespace unchanged.
- Version remains `1.0.0` / code `1`.
- APK `aapt2` output resolves `application-icon` to `res/mipmap-anydpi-v26/ic_launcher.xml`.
- Default Flutter launcher icon is no longer used.

### iOS

Replaced all 15 `AppIcon.appiconset` PNGs with sizes derived from the supplied artwork:

- 20, 29, 40, 60, 76, 83.5, and 1024 point/scale variants.
- `Contents.json` already referenced the correct filenames and was left unchanged.
- All iOS icons are RGB without alpha.

iOS build/run was **not** performed because this is a Windows environment without Xcode.

### Files Changed

Android:

- [mdpi ic_launcher](arttaste/app/android/app/src/main/res/mipmap-mdpi/ic_launcher.png)
- [hdpi ic_launcher](arttaste/app/android/app/src/main/res/mipmap-hdpi/ic_launcher.png)
- [xhdpi ic_launcher](arttaste/app/android/app/src/main/res/mipmap-xhdpi/ic_launcher.png)
- [xxhdpi ic_launcher](arttaste/app/android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png)
- [xxxhdpi ic_launcher](arttaste/app/android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png)
- Five matching `ic_launcher_foreground.png` files.
- [ic_launcher.xml](arttaste/app/android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml)
- [ic_launcher_background.xml](arttaste/app/android/app/src/main/res/values/ic_launcher_background.xml)

iOS:

- All PNGs under `app/ios/Runner/Assets.xcassets/AppIcon.appiconset/` were replaced.

Source/tooling:

- [arttaste_icon_1254.png](arttaste/app/assets/branding/arttaste_icon_1254.png) — supplied master.
- `arttaste_icon_1024.png`
- `arttaste_icon_512.png`
- `arttaste_foreground_432.png`
- [generate_app_icon.py](arttaste/scripts/generate_app_icon.py)

No Flutter screens, navigation, profile, Hidden Gems, recommendation, catalog, Firebase, Firestore rules, backend, Render, R2, or deployment files were changed.

---

## 4. Verification

### Static checks

```text
flutter analyze
No issues found
```

### Tests

```text
Flutter tests: 159 passed
```

Backend, data, and rules suites were not rerun for this icon-only phase because no backend, data, or rules files changed.

### Build

```text
flutter build apk --debug
SUCCESS
```

Built with the existing local demo defines:

```text
USE_FIREBASE_EMULATOR=true
FIREBASE_EMULATOR_HOST=127.0.0.1
API_BASE_URL=http://127.0.0.1:8000
```

### APK resource inspection

```text
application-label: ArtTaste
application-icon: res/mipmap-anydpi-v26/ic_launcher.xml
```

All launcher mipmap entries in the APK are derived from the supplied PNG. The default Flutter logo is no longer used.

### Physical Android device

Device: `24117RN76O`, Android SDK 36.

- Installed the rebuilt debug APK successfully.
- Opened the launcher app drawer after a reboot to refresh the icon cache.
- The launcher shows the supplied ivory/ink/orange/ochre/rose/teal artwork with the label **ArtTaste**.
- The supplied image is visible in the Android application-info screen as well.
- The app launched successfully to its Discover UI.

The local demo Firebase/FastAPI services were not running, so For You displayed its temporary unavailable state; that is environmental and not an icon or launch failure.

---

## 5. Limitations

1. iOS assets are configured but not built or device-verified because Xcode/macOS is unavailable.
2. The adaptive launcher mask crops the supplied image’s outer black margin; the interior artwork remains visible and was physically checked.
3. No Android 13 monochrome/themed icon variant was added.
4. No dedicated legacy round-icon PNG was added; the standard adaptive/legacy `ic_launcher` path is used.
5. Branding sources are intentionally not bundled into the Flutter app.
6. The local demo services were off during the launch check, so only the Discover shell/error state was observed; full data-backed operation was not re-verified in this phase.

---

## 6. Final Assessment

The supplied PNG has replaced the default Flutter launcher icon across Android legacy and adaptive resources and the full iOS AppIcon set. Android was installed and physically verified in the launcher, the application label/package remain unchanged, and the Flutter analyze/test/build checks pass.

No app screens, data, backend, R2, Render, Firebase configuration, or deployment state were changed. No commit or push was performed.
