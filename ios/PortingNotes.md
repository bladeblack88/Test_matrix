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


## Android activation flow mapped

The decompiled Android Retrofit interface confirms these JSON-body POST operations:

- `POST /api/v1/auth/app/activate` with `app_guid`; response fields `activation_code` and `expires_in`.
- `POST /api/v1/auth/app/activate/check` with `activation_code`; response fields `access_token` and `refresh_token`.
- Refresh interface: `POST /api/v1/auth/app/refresh` (request DTO and refresh handling still need to be mapped before implementing it).

The iOS client now generates and persists a stable app GUID, requests and displays an activation code, accepts a code for confirmation, and stores the returned tokens in the iOS Keychain. The activation UI is the initial screen when no access token is stored.

## Channel-library work

The channel screen now includes local search, All/Favorites/Recent/Popular/HD filters, persistent favorites, and recent/popular counters. It accepts a channel list through `setChannels(_:)`; it intentionally does not send guessed IPTV requests or fabricate sample streams.

The IPTV catalog request signatures, authentication header rules, response envelope and stream URL conversion still need exact mapping from the Android implementation before connecting live channels.


## Verified IPTV catalog contract

The Android Retrofit service confirms these GET requests to `https://iptv.matrix.online/server/load.php`:

- Channels: `type=itv`, `action=get_all_channels`. The response envelope is `js.data`.
- Genres: `type=itv`, `action=get_genres`, `JsHttpRequest=1-xml`. The response contains a `js` list.
- EPG method signature uses `ch_id`, `type`, `action`, `date`, and `p`; exact EPG action values and pagination behavior remain to be mapped.
- Archive link: `type=tv_archive`, `action=create_link`, `cmd=auto /media/{channel-id}.mpg`, `JsHttpRequest=1-xml`.

The Android channel DTO fields are `id`, `name`, `number`, `cmd`, `descr`, `tv_genre_id`, `status`, `archive`, `enable_tv_archive`, `fav`, `cur_playing`, and `hd`. The iOS API adapter now calls the confirmed channel/genre GET operations, reads the channel list from `js.data`, and normalizes `udp://` stream commands through `http://unitv.matrix.online/udp/`.

The channel screen now loads the live channel list at startup and on pull-to-refresh. Playback, EPG, and archive still need real-device/service verification; a successful simulator compile does not prove that the Matrix account or every stream format will work on iOS.

## Current iPad port progress (2026-11-28)

- The GitHub Actions pipeline now successfully builds an unsigned device `.ipa` in addition to the simulator app. Latest successful run: https://github.com/bladeblack88/Test_matrix/actions/runs/46157717587
- The `MatrixIPTV-unsigned-IPA` artifact is a device build but is not signed for installation. It must be signed with a valid Apple provisioning profile before iPadOS will install it.
- Channel catalogue and genre loading are connected to the confirmed IPTV requests. The iPad list has search, genre/category filters, favorites, recent and popular ordering.
- Archive-link creation is now wired to the exact Android request: `type=tv_archive`, `action=create_link`, `cmd=auto /media/{channel-id}.mpg`, `JsHttpRequest=1-xml`. The player exposes an Archive action for channels whose DTO enables archive.
- Token refresh is mapped to `POST /api/v1/auth/app/refresh` with JSON `refresh_token`; the iOS client now has a refresh operation and stores the returned token pair.
- The archive response parser and real server playback still require validation. EPG schedule action values have not yet been established from the decompiled client, so no guessed EPG request is sent.
- Playback compatibility remains device-dependent: AVPlayer on iOS 12 does not support every codec/container that Android's player may support.
