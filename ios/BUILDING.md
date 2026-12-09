# Native iOS build and verification

This client is a native SwiftUI application. It does not embed the Web client in a WebView.

## Requirements
- Xcode with iOS 17 SDK or newer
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
The current milestone is a UI prototype. Message submission only adds the user's message to local in-memory state. There is no model inference, API client, account system, cloud history, or attachment/voice processing yet.

The iOS input surface uses SwiftUI materials and native controls. Keep the chat composer and navigation native when connecting the future ORIGIN API.
