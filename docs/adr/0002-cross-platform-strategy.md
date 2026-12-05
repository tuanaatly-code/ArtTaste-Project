# ADR 0002 — Cross-platform Flutter, Android-first development

## Status

Accepted.

## Context

Flutter is the main subject of the course. The application must target Android and iOS. The current development machine runs Windows, which cannot build iOS.

## Decision

- Create one Flutter project with both `android` and `ios` platform folders.
- Use Android as the primary local build and test target.
- Keep all business logic and UI in shared Dart code.
- Choose packages that support both platforms.
- Document macOS/Xcode steps for iOS instead of removing the iOS target.
- Never claim iOS has been tested on Windows.

## Consequences

### Positive

- The project remains genuinely cross-platform.
- The course requirement is met without pretending Windows can build iOS.
- Most work is testable locally on Android.

### Negative

- iOS-specific issues may remain undiscovered until a Mac is available.
- Some plugins must be checked for iOS support before adoption.
- Final iOS verification requires access to macOS.
