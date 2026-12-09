# ORIGIN Chat client architecture

## Responsibility boundaries

- ORIGIN model/training/runtime: maintained in the separate `Origin-Project` repository.
- ORIGIN Chat: presentation, client-side interaction, and (in a later milestone) network transport.
- The chat clients must not import model implementation code or duplicate model internals.

## Current milestone: UI only

The Web client is React + Vite. The iOS client is native SwiftUI. Both currently keep draft messages in local in-memory state and do not send inference requests.

## Planned integration boundary (not implemented)

When the model service is ready, both clients will call a versioned HTTP API. The API contract will be defined independently of either UI implementation. No API keys, model weights, training code, or provider secrets belong in either client.

Planned client responsibilities:
1. Render conversation messages and streaming states.
2. Submit user input to the shared API.
3. Render structured text, code, and error states.
4. Keep platform-native controls (especially the iOS composer) native.

The API, authentication, persistence, streaming, attachments, and voice processing are explicitly out of scope until the UI milestone is verified.
