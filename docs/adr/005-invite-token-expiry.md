# ADR-005: Invite Token Expiry Mechanism

## Status

Accepted

## Context

`invite_token` in sessions table has no expiry mechanism. Tokens are valid forever once created. This is a security risk — leaked or old tokens can be used indefinitely to access interview sessions.

Current state:
- Token: 64-char hex string, auto-generated on session creation
- No `token_expires_at` column
- No validation in `CandidateSessionController`
- Token in URL path (not httpOnly cookie)

## Decision

Add `token_expires_at` column to sessions table. Validate token expiry in controller. Set default TTL to 24 hours.

### Architecture

```
Session Creation:
  session.token_expires_at = Time.current + 24.hours

Token Validation (CandidateSessionController):
  if session.token_expires_at < Time.current
    render 404 "Session not found"
  end
```

### Configuration

```ruby
# app/models/session.rb
TOKEN_TTL = 24.hours
```

### Files

| File | Purpose |
|------|---------|
| `api/db/migrate/xxx_add_token_expires_at_to_sessions.rb` | Migration |
| `api/app/models/session.rb` | Add `TOKEN_TTL`, set expiry on creation |
| `api/app/controllers/candidate_session_controller.rb` | Validate expiry |

## Consequences

### Positive
- Security: expired tokens cannot be used
- Configurable TTL via constant
- Audit trail via `token_expires_at` column
- Consistent with security best practices

### Negative
- Requires database migration
- Existing sessions need backfill (set `token_expires_at = created_at + 24.hours`)
- Users with expired tokens must request new invite from assessor

### Risks
- If TTL too short, users may be mid-interview when token expires (mitigated: 24h is generous)
- Backfill migration may affect existing sessions (mitigated: non-destructive, only adds column)
