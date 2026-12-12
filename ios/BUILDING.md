# Native iOS build and verification

This client is a native SwiftUI application. It does not embed the Web client in a WebView.

## Requirements
- Xcode 26 or newer (the iOS 26 SDK is required to compile the native Liquid Glass composer)
- The app deployment target remains iOS 17; iOS 17–25 use the documented material fallback
- XcodeGen

## Generate and open
```sh
brew install xcodegen
cd ios
xcodegen generate
open OriginChat.xcodeproj
```

## Simulator build
```sh
xcodebuild -project OriginChat.xcodeproj \
  -scheme OriginChat \
  -sdk iphonesimulator \
  -configuration Debug \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO build
```

## Current scope
The current iOS client has a native SwiftUI chat UI and an ORIGIN API client. The API can authenticate and list available models; actual chat inference remains unavailable until the inference runtime is connected. Conversation history is in-memory only, and attachment/voice processing is not implemented.

On iOS 26 and newer, the floating chat composer uses SwiftUI's native `.glassEffect(.regular.interactive(), in:)` Liquid Glass API. On iOS 17–25 it falls back to `.regularMaterial`. Keep the composer independent from the full-width bottom safe-area background.
