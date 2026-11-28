# Android reverse-engineering notes for the iOS port

## Confirmed package facts
- Android package: `online.matrix.matrixiptv`
- Android app version in manifest: `2.8.1`
- Android min SDK 24; target SDK 36
- Android UI is Jetpack Compose
- Android main database: `inmatrix.db`

## Confirmed service hosts
- `https://tvapp.matrix.online` — app backend
- `https://iptv.matrix.online/server/load.php` — IPTV catalogue/EPG/archive API
- `https://monit.matrix.online` — monitoring/telemetry backend
- `http://iptv.matrixhome.net/server/icons/{id}.png` — channel icons
- `http://unitv.matrix.online/udp/{stream}` — UDP stream conversion/proxy

## IPTV API method signatures recovered from the Retrofit interface
All four operations target `/server/load.php`:
- `type`, `action`
- `type`, `action`, `JsHttpRequest`
- `type`, `action`, `ch_id`, `date`, `p`
- `type`, `action`, `cmd`, `JsHttpRequest`

Archive-link creation was observed with:
- `type=tv_archive`
- `action=create_link`
- `cmd=auto /media/{channel-id}.mpg`
- `JsHttpRequest=1-xml`

The exact activation/login credentials and full request sequence are not yet established. Do not send guessed requests or hard-code credentials.

## Main Room database schema
- `genres(id, title, order, alias)`
- `channels(id, title, streamUrl, genre_id, number, isHd, enableTvArchive, descr, cur_playing)`
- `favorites(channelId, addedAt)`
- `epg(channelId, day, startMs, stopMs, title, desc, cachedAt, markArchive, epgId)`
- `monitor_snapshots(id, timestamp, isSent, thermalZoneIds, thermalZoneNames, thermalZoneTemps, thermalZoneMaxTemps, memoryUsedMb, memoryTotalMb, storageUsedMb, storageTotalMb, networkRxBytes, networkTxBytes, cpuUsage)`
- `favorite_events(id, eventType, channelId, appGuid, sessionGuid, timestamp, isSent)`
- `channel_popularity(channelId, openCount, lastOpenedAt)`

## Compatibility risks
- iOS 12.5.8 uses UIKit; SwiftUI is unavailable.
- AVPlayer can play HLS and formats supported by the installed iOS version, but cannot be assumed to support every Android Media3/ExoPlayer input.
- Android's UDP conversion service is plain HTTP. Its availability, ATS policy, and compatibility must be verified before use on iOS.
- Picture-in-picture, background audio, and archive seek behaviour require device-level testing.
- iOS does not expose the same low-level thermal/CPU/network telemetry as Android. Monitoring must be redesigned rather than copied blindly.


## Verified build

- GitHub Actions run: https://github.com/bladeblack88/Test_matrix/actions/runs/46156372022
- Result: `BUILD SUCCEEDED` (Xcode 16.4, macOS 15)
- Artifact: `MatrixIPTV-simulator-app` (simulator `.app`, 14-day retention)
- This confirms project structure and current Swift sources compile for the iOS Simulator with an iOS 12 deployment target. It does not validate playback against the IPTV service and is not an installable build for a physical iPad.

## Remaining release work

1. Reconstruct the activation/session flow from the Android client before making authenticated service calls.
2. Implement channel and genre synchronization and local persistence.
3. Implement favorites, search, EPG and archive playback.
4. Test supported stream formats on iOS 12 and handle unsupported formats explicitly.
5. Create a device build and sign it using a valid Apple development/distribution provisioning profile before installing on iPad.
