# ADR-004: Toast Notifications with Sonner

## Status

Accepted

## Context

All form pages (AssessmentNew, AssessmentEdit, VacancyNew, VacancyEdit) redirect immediately after successful submission without any success feedback. Users don't know if their action succeeded — they only see a new page.

Current state:
- No success feedback on any form page
- Users must guess if submission succeeded
- Some pages use `alert()` in development (not in production)

## Decision

Install **Sonner** toast library and create `useToast` hook for success notifications.

### Architecture

```
// App.tsx
import { Toaster } from 'sonner';
<Toaster position="top-right" />

// In form pages
const { toast } = useToast();
toast.success('Assessment created successfully');
```

### Why Sonner over alternatives

| Library | Size | Bundle Impact | Verdict |
|---------|------|---------------|---------|
| Sonner | 5KB | Minimal | **Selected** |
| React Hot Toast | 8KB | Low | Good alternative |
| Notistack | 12KB | Medium | Overkill |
| Custom | 0KB | None | No animation, no dismiss |

### Files

| File | Purpose |
|------|---------|
| `web/src/hooks/useToast.ts` | New: toast hook wrapper |
| `web/src/App.tsx` | Add `<Toaster>` component |
| 4 page files | Add success toast after redirect |

## Consequences

### Positive
- Professional UX with animated, dismissible toasts
- Accessible (aria-live, keyboard dismiss)
- Lightweight (~5KB)
- Consistent success feedback across all forms

### Negative
- Adds 1 new dependency (sonner)
- Adds 1 new hook (~20 lines)
- Requires updating 4 form pages
