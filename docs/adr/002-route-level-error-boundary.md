# ADR-002: Route-Level ErrorBoundary

## Status

Accepted

## Context

ErrorBoundary component exists in `web/src/components/ErrorBoundary.tsx` but is never imported or used in `App.tsx`. When an unhandled JavaScript error occurs, the entire React app crashes with a white screen — no recovery possible.

Current state:
- `ErrorBoundary` component: exists, functional, has retry via `window.location.reload()`
- `App.tsx`: does not import or use ErrorBoundary
- Route structure: all routes are children of `<Routes>` in App.tsx

## Decision

Wrap `<Routes>` with `<ErrorBoundary>` at route level in App.tsx. Create `RouteErrorBoundary` component that provides:
- "Something went wrong" message
- Retry button (reload page)
- Navigation back to home

### Architecture

```
<App>
  <ErrorBoundary fallback={<RouteErrorBoundary />}>
    <AssessorLayout>
      <Routes>
        <Route path="/assessments" element={<AssessmentListPage />} />
        ...
      </Routes>
    </AssessorLayout>
  </ErrorBoundary>
</App>
```

### Files

| File | Purpose |
|------|---------|
| `web/src/components/RouteErrorBoundary.tsx` | New: route-level error boundary UI |
| `web/src/App.tsx` | Import + wrap Routes with ErrorBoundary |

## Consequences

### Positive
- Unhandled JS errors no longer crash the entire app
- User can recover via retry or navigation
- Granular enough — one boundary per route group

### Negative
- Adds 1 new component (~50 lines)
- Catches ALL unhandled errors in routes (may hide bugs)

### Risks
- ErrorBoundary only catches errors in lifecycle methods and constructors, not event handlers (known React limitation)
