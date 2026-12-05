# Phase 17 — Final Device Verification Report

**Date:** 5 December 2026  
**Status:** **PARTIAL** — installation, session, themes, CMA/Met images, feed, and authenticated backend passed; direct AIC rendering and preference-specific category checks were not exercised.

---

## 1. Installation — PASS

| Item | Result |
|---|---|
| Device count | 1 |
| Existing app uninstalled | No |
| App data/cache cleared | No |
| Install command | `adb install -r app/build/app/outputs/flutter-apk/app-debug.apk` |
| Result | **Success** |
| Package | `com.arttaste.arttaste` |
| Version | 1.0.0 (versionCode 1) |
| Update time | 2026-12-05 20:21:55 |
| APK size | 172,676,459 bytes |
| APK SHA-256 | `2F1F17BA0835F49E038E67410D0233B9D709AA5A8D1B352460E14A44367372EC` |
| Signing certificate | `5893CF255474446B44BAE837EC79AA3AEE338070B60C57ECEA64A2DFE62AB71B` |

The certificate matches the previously installed app. The install succeeded without uninstall or data loss.

Startup log:

```text
MMC_CONFIG emulator=false host=10.0.2.2
api=https://arttaste-recommendation-trial.onrender.com
Firebase initialized: [DEFAULT]
```

App process remained alive; no current-process `E/flutter` or fatal exception was observed.

---

## 2. Authentication and Session — PASS

- Existing production session restored automatically.
- Profile screen opened without a loading hang.
- Display name/avatar/featured works and preferences rendered.
- Home feed opened.
- No sign-in, registration, account change, or profile preference change occurred.

The test account identity is intentionally omitted from this report.

---

## 3. Theme Verification — PASS

The theme picker showed:

- Minimal Gallery
- Art Journal
- Vintage Museum
- Colorful Scrapbook
- Modern Curator
- Accents: Warm, Cool, Pastel, Dark, Neutral

Template cards showed visibly distinct tinted backgrounds. The original selection was **Modern Curator + Dark**.

### Change and persistence test

1. Selected **Warm** and saved.
2. Profile page changed to a clearly visible peach/tinted background.
3. Force-stopped and relaunched the app.
4. Profile restored the warm background.
5. Reopened Profile Design and restored the original **Dark** accent.
6. Confirmed the profile returned to its original neutral gray/beige background.

The warm and dark results were visibly distinct. Text, cards, icons, and buttons remained readable. Automated tests also enforce at least 7:1 editorial ink contrast on every palette background.

Theme swatch comparison: [PHASE_15_THEME_SWATCHES.png](PHASE_15_THEME_SWATCHES.png)

The original profile design was restored after testing.

---

## 4. Images

### Cleveland — PASS

- Hidden Gems showed a Cleveland work with its image rendered.
- No broken-image placeholder was visible.

### Met — PASS

- Multiple Met works rendered in the feed and profile featured strip.
- Images loaded correctly without excessive cropping.

### AIC — PARTIAL

- All 7 AIC IIIF URLs returned HTTP 200 `image/jpeg` with both required headers.
- The new APK contains the host-scoped AIC header logic and unit tests pass.
- No AIC work appeared in this account’s current feed, so direct on-device AIC rendering was not observed.
- No preference was changed solely to force an AIC recommendation.

### Fallback — existing behavior retained

The image widget source still has the same placeholder/fallback path and unit tests for empty URLs and non-AIC header behavior pass.

---

## 5. Catalog and Recommendations — PARTIAL

Observed:

- Newly imported Met works appeared in the feed (e.g. Met Renaissance portraits).
- Cleveland works appeared in Hidden Gems and the profile.
- Feed loaded without endless loading or an unhandled error.
- No like, dislike, save, or unsave action was taken.
- No preference change was made for category testing.

Not directly exercised in the installed account:

- AIC work in the feed
- Cubism-specific feed
- Abstract Art-specific feed
- Abstract theme-specific feed
- Mythology/Everyday Life-specific feed

Those combinations were verified by the existing backend simulation and staging tests, not by changing this account’s preferences.

---

## 6. Backend — PASS

- Authenticated feed request against `https://arttaste-recommendation-trial.onrender.com` succeeded.
- First load after install showed `Finding your starting point…` and completed successfully after the Render service warmed up.
- Approximate cold-start observation: the loading state lasted on the order of a minute before cards appeared; it did not hit the 90-second timeout or produce an error.
- No Render settings, environment variables, or deployments were changed.
- No credentials or tokens were logged.

---

## 7. Safety State

- No uninstall.
- No app data/cache clear.
- No device reset.
- No new Auth user.
- No likes, dislikes, saves, or unsaves.
- No preference changes.
- Only the explicitly permitted theme-persistence test changed profile design (Warm then restored to original Dark).
- No Firebase rules/indexes, Render, R2, billing, or production catalog changes.

---

## 8. Remaining Issues

1. AIC image rendering was not directly observed on-device because no AIC artwork was in the current account’s feed and preferences were not changed to force one.
2. Cubism/Abstract Art/Abstract theme/Mythology/Everyday Life feed combinations were verified by backend simulation, not by changing profile preferences on the device.
3. Abstract Art remains one work; Surrealism, Contemporary Art, Digital Art, and Contemporary period remain hidden.
4. Cubism + Painting returns 4 matching due the per-artist diversity cap.
5. Render cold start is slow (on the order of a minute) but completed successfully.

---

## 9. Final Verdict

**PARTIAL.**

The rebuilt APK installs over the existing app without data loss, the existing session restores, themes are visibly distinct and persistent, CMA/Met images render, the new catalog appears, and authenticated recommendations work. AIC rendering and category-specific feed checks remain unverified on this account; no preferences were changed to force them.
