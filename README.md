# ORIGIN Chat

ORIGIN Chat is the client application for the ORIGIN AI ecosystem. The model implementation remains in the separate `Origin-Project` repository.

## Structure
- `web/`: responsive browser prototype built with Vite + React.
- `ios/`: native SwiftUI client source and XcodeGen project definition.

## Current milestone
The Web client now has an authenticated ORIGIN API connection flow. The native SwiftUI client also has an API transport and Keychain-backed client-key storage. Live inference still requires a running ORIGIN API server, a client key, and a configured trained checkpoint. Both clients will later use a shared versioned HTTP API.

## Run Web
```sh
cd web && npm install && npm run dev
```

## Generate iOS project
Install XcodeGen, then:
```sh
cd ios && xcodegen generate && open OriginChat.xcodeproj
```
The native app targets iOS 17+. No WebView is used for the iOS interface.
