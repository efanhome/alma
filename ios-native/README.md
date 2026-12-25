# Alma for iPhone (native)

A SwiftUI rewrite of the phone app. v1 is a thin client: the phone drives
your Mac over the relay (or the local network), and every message, model
and setting comes from the Mac's Alma. There is no in-app local mode.

## Layout

```
ios-native/
  project.yml            XcodeGen spec (the .xcodeproj is generated, not committed)
  Alma/
    App/                 AlmaApp entry, AppModel (session, threads, models), RootView
    Pairing/             PairingLink parser, PairingView (QR / paste), QRScannerView
    Relay/               RelayCrypto (E2E envelope) + RelayTunnel (relay WebSocket)
    Networking/          Backend (direct or tunnelled transport), AlmaAPI (REST), ThreadSocket (/ws/threads)
    Threads/             ThreadsView: list, search, swipe actions, connection banner
    Chat/                ThreadModel + ThreadLedger + DeltaAccumulator (stream state),
                         ChatView, MessageRow, ComposerView, ModelPickerView
    Markdown/            Streaming-aware Markdown (MarkdownUI) + Highlightr code blocks
    Settings/            SettingsView
    Agents/              herdr coding agents on the Mac: list, chat transcript, screen, prompts
    Design/              Theme tokens (accent, surfaces, radii, spacing)
    Support/             JSONValue, Keychain, Haptics, RemoteImage
    Resources/           Assets (icon, accent, launch background)
```

State rules mirror the desktop `threadStateLedger`: live WebSocket writes
are tracked in `ThreadLedger`, and a REST snapshot may only drop a message
when it was requested after that message's last live write.

## Toolchain (branch `ios-16.2-support`: iOS 16.2+)

- Xcode 26+ / Swift 6 (strict concurrency); deployment target **iOS 16.2** (app, widgets, share extension, tests).
- Observation is back-ported via [Perception](https://github.com/pointfreeco/swift-perception) pinned to `2.0.11`:
  `@Perceptible` / `@PerceptionIgnored` / `PerceptionRegistrar` delegate to native Observation on iOS 17+ and use
  Perception's fine-grained tracking below iOS 17. Views and escaping view closures wrap their content in
  `WithPerceptionTracking` (bodies forward via `_observedBody`). `@CompatBindable` replaces `@Bindable` on both OS paths.
- Compatibility shims live in `Alma/Design/CompatOSModifiers.swift` and `CompatContentUnavailableView.swift`.
- Known iOS 16.2 differences (native features kept on iOS 17+ via `#available`): Metal stitchable shader effects
  (`Shimmer`, `SendRipple`, `TouchRipple`), keyframe animations (`SubagentFace`, `SendRipple`), `symbolEffect`/`blurReplace`/`numericText(value:)`
  and `sensoryFeedback` fall back to static/opacity equivalents; empty states use `CompatContentUnavailableView`;
  the Quick Chat home-screen widget uses `StaticConfiguration` (tap opens a new chat, no long-press intent picker).
- Installing on your own iPhone: regenerate with `xcodegen generate` and build Debug (or Release with the iOS 27 SDK) with your
  own Apple team (`DEVELOPMENT_TEAM`, bundle identifiers and entitlements/profile), then `simctl`/`devicectl` or Xcode install.
  Free Personal Team signing requires removing `aps-environment` (push notifications then unavailable).
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`
- SwiftPM dependencies (resolved by Xcode): swift-markdown-ui, Highlightr

```sh
cd ios-native
xcodegen generate        # writes Alma.xcodeproj
open Alma.xcodeproj
```

## Dev loop against a local Alma

Run a hidden dev instance of the desktop app (never the one you use):

```sh
env -u ELECTRON_RUN_AS_NODE ALMA_START_HIDDEN=1 ALMA_USER_DATA_DIR=/tmp/alma-native pnpm dev
```

It picks the first free port from 23001 upward; check `/api/health` on
23001..23005 to find it. Add a mock provider so no real model is billed:

```sh
curl -s -X POST http://127.0.0.1:$PORT/api/providers -H 'content-type: application/json' \
  -d '{"name":"MockLLM","type":"custom","apiFormat":"openai-chat","baseURL":"http://127.0.0.1:18901/v1","apiKey":"x","enabled":true}'
```

(`type: custom` + `apiFormat: openai-chat`; the field is `baseURL`.)

Debug builds honour a few environment variables so the simulator can be
driven headlessly (pass them as `SIMCTL_CHILD_<NAME>` to `simctl launch`):

| Variable | Effect |
| --- | --- |
| `ALMA_DEV_BASE_URL` | Auto-pair with a plaintext backend, e.g. `http://127.0.0.1:23002` |
| `ALMA_DEV_OPEN_THREAD` | Push this thread id on launch |
| `ALMA_DEV_SCREEN` | `settings` opens the Settings sheet, `models` opens the model picker |

Headless build + screenshot:

```sh
U=$(xcrun simctl list devices available | grep -m1 'iPhone 17 Pro' | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot $U
xcodebuild -project Alma.xcodeproj -scheme Alma -configuration Debug \
  -destination "platform=iOS Simulator,id=$U" -derivedDataPath /tmp/alma-dd \
  CONFIGURATION_BUILD_DIR=/tmp/alma-out CODE_SIGNING_ALLOWED=NO build
xcrun simctl install $U /tmp/alma-out/Alma.app
SIMCTL_CHILD_ALMA_DEV_BASE_URL=http://127.0.0.1:23002 xcrun simctl launch $U me.yetone.alma
xcrun simctl io $U screenshot shot.png
xcrun simctl ui $U appearance dark   # or light
```

## Release

Release config uses manual signing (`Apple Distribution`, profile
`Alma App Store`, team `LY7MVTUDZG`) and bundle id `me.yetone.alma`, the
same App Store Connect app ("Alma Agent", 6814075305) the Capacitor build
shipped under. Bump `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` in
`project.yml`, regenerate, then archive and upload with `altool`/ASC API.
