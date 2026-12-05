# iOS Development Notes

ArtTaste is a single Flutter codebase targeting both Android and iOS. The current development machine is Windows, so iOS cannot be compiled, signed, or run locally.

## What is maintained on Windows

- The `app/ios/` platform folder.
- Shared Dart code and all business logic.
- Firebase configuration documentation for iOS.
- Plugin choices that support iOS.
- Layouts that respect iOS safe areas and use `MaterialApp`/`Cupertino`-compatible widgets.
- The `pubspec.yaml` dependency set, checked for iOS support.

## Current iOS project mode

Flutter 3.50 generated the iOS project without a `Podfile`; the project references a generated Swift Package (`FlutterGeneratedPluginSwiftPackage`). This is the newer Swift Package Manager path.

On macOS:

1. Run `flutter build ios` or `flutter run`.
2. Flutter resolves the generated Swift package.
3. If a plugin requires CocoaPods, Flutter will prompt and generate a `Podfile`.
4. If a `Podfile` exists, run `pod install` from `app/ios/`.
5. Open `Runner.xcworkspace`, not `Runner.xcodeproj`.

Do not add CocoaPods files manually unless Flutter actually requires them. The exact mode must be verified on macOS.

## What requires macOS and Xcode

| Task | Why |
|---|---|
| `flutter build ios` | Requires Xcode toolchain |
| Running on iOS Simulator | Requires Xcode Simulator |
| Running on a physical iPhone | Requires Xcode signing/provisioning |
| `pod install` | CocoaPods runs on macOS, if the project uses it |
| Adding `GoogleService-Info.plist` to the Runner target | Must be done in Xcode |
| App Store/TestFlight build | Requires Apple developer account and Xcode |

## macOS checklist

```bash
# 1. Install Flutter and Xcode, then:
flutter doctor
sudo xcodebuild -runFirstLaunch

# 2. From app/
flutter pub get
flutter build ios --no-codesign

# 3. If a Podfile exists:
cd ios
pod install
cd ..

# 4. Open the workspace, not the project
open ios/Runner.xcworkspace
```

In Xcode:

1. Select the `Runner` target.
2. Set the bundle identifier (`com.arttaste.arttaste`).
3. Choose a development team for signing.
4. Add `GoogleService-Info.plist` to the `Runner` target if Firebase is configured.
5. Run on a simulator or device.

## Firebase on iOS

- Create an iOS app in the Firebase console with the same bundle identifier used in Xcode.
- Download `GoogleService-Info.plist`.
- Add it to the Xcode project, not just the filesystem.
- Keep the file out of version control by default; it is ignored in `.gitignore`.
- If using `flutterfire configure`, generate both Android and iOS options in one step.
- On Windows, Android configuration can be generated now; iOS configuration must be added later on macOS or with the iOS app's plist downloaded manually.

## Plugin policy

Before adding a Flutter package, verify it lists both Android and iOS support on pub.dev. If a package is Android-only, wrap the feature behind a platform check or choose an alternative. Do not let a convenience plugin silently break the iOS target.

## What we will and will not claim

- We can claim the iOS project is maintained and the Dart code is platform-neutral.
- We cannot claim the iOS app has been built or tested until it has been run on macOS/Xcode.
- The final report should state this limitation explicitly.
