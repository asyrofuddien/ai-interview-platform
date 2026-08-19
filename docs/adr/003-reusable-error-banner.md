# ADR-003: Reusable ErrorBanner Component

## Status

Accepted

## Context

After implementing error states in 5 pages (ADR-001), each page needs its own error UI. Without a shared component, error banner styling and retry logic will be duplicated across pages — violating DRY principle.

Current state (after ADR-001):
- 5 pages have error states
- Each page would need its own error banner markup
- No shared error UI component

## Decision

Create `ErrorBanner` component that accepts `message`, `onRetry`, and optional `variant` props. Use across all error states.

### Architecture

```
<ErrorBanner
  message="Failed to load assessment"
  onRetry={() => refetch()}
  variant="error"  // "error" | "warning" | "info"
/>
```

### Component API

| Prop | Type | Default | Description |
|------|------|---------|-------------|
| `message` | `string` | required | Error message to display |
| `onRetry` | `() => void` | required | Callback when retry clicked |
| `variant` | `"error" \| "warning" \| "info"` | `"error"` | Visual variant |

### Files

| File | Purpose |
|------|---------|
| `web/src/components/ErrorBanner.tsx` | New: reusable error banner |
| 5 page files | Import and use ErrorBanner |

## Consequences

### Positive
- Consistent error UI across all pages
- Single source of truth for error styling
- Easy to add new error states in future
- Testable as standalone component

### Negative
- Adds 1 new component (~80 lines)
- Requires updating 5 existing pages
