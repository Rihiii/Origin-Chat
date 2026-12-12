# ORIGIN Chat client architecture

## Responsibility boundaries

- ORIGIN model/training/runtime and authenticated HTTP API: maintained in the separate `Origin-Project` repository.
- ORIGIN Chat: presentation, client-side interaction, and transport to the shared ORIGIN API.
- Chat clients must not import model implementation code or duplicate model internals.
- The ORIGIN administrator secret is server-only and must never be entered into either client.

## Shared API contract

Both clients use the same versioned API:
- `GET /health` — public service health.
- `GET /v1/models` — authenticated list of checkpoint-backed models. Returns an empty `data` list until a checkpoint-backed inference runtime is connected.
- `POST /v1/chat/completions` — authenticated OpenAI-compatible chat request.

The server issues client-specific keys through its administrator endpoint. Only a SHA-256 hash is stored server-side. The raw client key is shown once and must be treated as a secret.

## Web client

The React + Vite client supports API Base URL, ORIGIN client API key, and Supabase Publishable Key settings. It keeps these values in the current browser tab's `sessionStorage`, sends the ORIGIN key as `Authorization: Bearer` and the Supabase key as `apikey`, fetches available models, and sends chat messages to `/v1/chat/completions`. The API must allow the deployed web origin through `ORIGIN_CORS_ORIGINS`. Production use requires HTTPS. The web client must never receive `ORIGIN_ADMIN_KEY`.

## Native iOS client

The iOS interface remains native SwiftUI. It sends requests to the same `/v1/models` and `/v1/chat/completions` endpoints with the ORIGIN key in `Authorization: Bearer` and the Supabase Publishable Key in `apikey`. The ORIGIN API key is stored in iOS Keychain; the public Supabase key and non-secret API Base URL are stored in app preferences. Native iOS networking is not subject to browser CORS rules.

## Current integration boundaries

- Chat requests are non-streaming in the current clients.
- Conversation UI state is currently in memory; server-side per-key history is available only through the ORIGIN native engine's runtime path.
- A model is selectable only when its trained checkpoint is configured and advertised by `/v1/models`.
- The Supabase Edge Function and API-key database provide the control plane. The API Base URL is `https://<project>.supabase.co/functions/v1/origin-api`. The web deployment origin must be explicitly allowlisted in `ORIGIN_CORS_ORIGINS`. A separate inference runtime and trained checkpoint are still required for live inference.
- Attachments, voice processing, and cloud-synced chat history remain future work.
