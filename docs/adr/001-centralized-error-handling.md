# ADR-001: Centralized Error Handling with Custom Hook

## Status

Accepted

## Context

The platform has 5 pages with silent error handling (`.catch(() => {})`). When backend fails or data not found, users see blank pages with no explanation. This is a P0 issue — silent failures break user trust and make debugging impossible.

Current state:
- AssessmentEditPage, AssessmentInvitePage, PortfolioPage, VacancyEditPage, FitGapReportPage all use `.catch(() => {})`
- No error state in any of these pages
- ErrorBoundary exists but is not wired in App.tsx

## Decision

Implement a **custom hook `useFetchWithState<T>`** that centralizes fetch logic with loading, error, and retry states. Wire ErrorBoundary at route level.

### Architecture

```
useFetchWithState<T>(url, options)
  → returns { data, loading, error, retry }

<ErrorBoundary fallback={<RouteErrorBoundary />}>
  <Routes>...</Routes>
</ErrorBoundary>
```

### Files

| File | Purpose |
|------|---------|
| `web/src/hooks/useFetchWithState.ts` | Custom hook for fetch with state |
| `web/src/components/RouteErrorBoundary.tsx` | Route-level error boundary |
| `web/src/App.tsx` | Wire ErrorBoundary around Routes |
| 5 page files | Replace `.catch(() => {})` with hook usage |

## Consequences

### Positive
- Reusable across all pages with fetch logic
- DRY — single source of truth for error handling
- Testable — hook can be unit tested independently
- Consistent error UX across the platform

### Negative
- Adds 1 new hook + 1 new component
- Requires refactoring existing fetch logic in 5 pages
- ~4 hours implementation time

### Risks
- Hook might be overkill for simple pages (low risk — hook is lightweight)
- ErrorBoundary might catch unrelated errors (mitigated by route-level granularity)
