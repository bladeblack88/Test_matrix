# Matrix IPTV — iOS port (starter)

Native UIKit implementation for iPad, with a deployment target of iOS 12.0 (therefore compatible with iOS 12.5.8).

## Current scope
- iPad split-view shell: channel list on the left, playback/details on the right.
- Channel, genre and EPG data models matching the Android Room schema.
- AVPlayer-based playback shell (HLS and other formats supported by the device; Android-only formats need a compatibility decision).
- URLSession API transport foundation.

## Important status
This is the first source-code scaffold, not yet a complete port and not yet a signed/installable IPA. The Android app's API uses several POST operations against `https://iptv.matrix.online/server/load.php`; request parameter values and the activation/login flow still need to be reconstructed before enabling live account access. No credentials or private tokens are included.

## Build
Open `MatrixIPTV.xcodeproj` in Xcode on macOS. Select an iPad simulator/device and build. Deployment target is iOS 12.0. A Mac with a compatible Xcode installation is required to compile, sign and install the app.

## Porting checklist
1. Reverse-engineer activation and authentication request sequence.
2. Map the Android API operations to typed Swift service methods.
3. Add SQLite persistence and migrations matching the Android tables.
4. Implement genre filters, favorites, recently watched, popular/HD lists.
5. Implement EPG, archive link creation and catch-up playback.
6. Verify stream compatibility on the actual iPad/iOS version.
7. Port settings and any user-visible analytics/monitoring only where justified and disclosed.


## Build status

The first GitHub Actions simulator build completed successfully with Xcode 16.4 on the macOS 15 runner. The app targets iOS 12.0 and the build artifact is named `MatrixIPTV-simulator-app` in the workflow run. This artifact is for the iOS Simulator only; it is not an installable iPad package. A separate device build and signing/provisioning step is still required for installation on a physical iPad.
