# ADR-006: Gemini Error Visibility to Client

## Status

Accepted

## Context

When Gemini API errors occur (quota exceeded, API key invalid, malformed response), the error is only logged server-side. The candidate's WebSocket connection is closed without any error message. The candidate sees a frozen interview screen with no explanation.

Current state:
- `on_error` callback in `live_client.rb`: only logs error
- WebSocket closed with code 1011 (internal error) — no message
- Candidate sees: "Briefly reconnecting..." banner, then connection lost
- No retry guidance

## Decision

Send error message to client via WebSocket before closing connection. Handle error message in frontend and display user-friendly error banner.

### Architecture

```
Backend (AudioWebSocketMiddleware):
  1. Catch Gemini error
  2. Send JSON: { type: "error", message: "Interview service unavailable" }
  3. Close WebSocket with code 1011

Frontend (useAudioWebSocket):
  1. Receive error message
  2. Set error state
  3. Display ErrorBanner with message + retry guidance
```

### Error Messages

| Error Type | Client Message |
|------------|----------------|
| API key missing | "Interview service is not configured. Please contact support." |
| Quota exceeded | "Interview service is temporarily unavailable. Please try again later." |
| API error | "Interview encountered an error. Please refresh the page." |
| Network error | "Connection to interview service lost. Please check your internet." |

### Files

| File | Purpose |
|------|---------|
| `api/app/channels/audio_websocket_middleware.rb` | Send error message before close |
| `api/app/clients/gemini/live_client.rb` | Pass error type/message to middleware |
| `web/src/hooks/useAudioWebSocket.ts` | Handle error message from WS |
| `web/src/pages/interview/InterviewPage.tsx` | Display error banner |

## Consequences

### Positive
- Candidate knows what went wrong
- Candidate can take action (retry, contact support)
- Better UX than frozen screen
- Debuggability: error type visible in UI

### Negative
- Requires changes in 2 layers (backend + frontend)
- Error messages must be user-friendly, not technical
- ~3 hours implementation time

### Risks
- Error messages may expose internal details (mitigated: use generic messages)
- WebSocket close after error may lose in-progress data (mitigated: interview can be restarted)
