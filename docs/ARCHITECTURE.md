# ORIGIN Chat client architecture

## Responsibility boundaries

- ORIGIN model/training/runtime and authenticated HTTP API: maintained in the separate `Origin-Project` repository.
- ORIGIN Chat: presentation, client-side interaction, and transport to the shared ORIGIN API.
- Chat clients must not import model implementation code or duplicate model internals.
- The ORIGIN administrator secret is server-only and must never be entered into either client.

## Shared API contract

Both clients use the same versioned API:
- `GET /health` — public service health.
- `GET /v1/models` — authenticated list of checkpoint-backed models.
- `POST /v1/chat/completions` — authenticated OpenAI-compatible chat request.

The server issues client-specific keys through its administrator endpoint. Only a SHA-256 hash is stored server-side. The raw client key is shown once and must be treated as a secret.

## Web client

The React + Vite client supports API Base URL and client API key settings. It keeps these values in the current browser tab's `sessionStorage`, fetches available models, and sends chat messages to `/v1/chat/completions`. The API must allow the deployed web origin through `ORIGIN_CORS_ORIGINS`. Production use requires HTTPS. The web client must never receive `ORIGIN_ADMIN_KEY`.

## Native iOS client

The iOS interface remains native SwiftUI. It sends requests to the same `/v1/models` and `/v1/chat/completions` endpoints. The API key is stored in iOS Keychain; the non-secret API Base URL is stored in app preferences. Native iOS networking is not subject to browser CORS rules.

## Current integration boundaries

- Chat requests are non-streaming in the current clients.
- Conversation UI state is currently in memory; server-side per-key history is available only through the ORIGIN native engine's runtime path.
- A model is selectable only when its trained checkpoint is configured and advertised by `/v1/models`.
- A running API process, persistent API-key database, trained checkpoint, HTTPS deployment, and correctly configured web CORS origin are required for live inference.
- Attachments, voice processing, and cloud-synced chat history remain future work.
