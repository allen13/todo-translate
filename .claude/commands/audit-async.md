# Audit Async Patterns

Audit the codebase for async anti-patterns that cause UI instability.

## What to Find

1. **Task.sleep() in Views**
   - Pattern: `Task.sleep` in any file under `Views/`
   - Problem: Arbitrary delays to fix timing issues
   - Fix: Use completion callbacks and proper state management

2. **Silent try? without error handling**
   - Pattern: `try?` without logging or error capture
   - Problem: Errors are swallowed, data may be lost
   - Fix: Use `saveWithResult()` or explicit error handling

3. **Direct service calls from Views**
   - Pattern: `try await service.method()` directly in View
   - Problem: Hard to test, no state management
   - Fix: Extract to ViewModel

4. **@Environment(\.dismiss) with async operations**
   - Pattern: `dismiss()` called after async work in same view
   - Problem: Race conditions with sheet presentation
   - Fix: Use `onComplete` callback pattern

5. **Multiple sheet @State booleans**
   - Pattern: Multiple `@State private var showing*Sheet` in same view
   - Problem: Race conditions when sheets interact
   - Fix: Use `SheetDestination` enum

## Output Format

Create a markdown table with:
| File | Line | Issue Type | Code Snippet | Recommended Fix |
|------|------|------------|--------------|-----------------|

## Commands to Run

```bash
# Find Task.sleep in Views
grep -rn "Task.sleep" ohana-note/Views/

# Find try? patterns
grep -rn "try?" ohana-note/ --include="*.swift" | grep -v Test

# Find multiple sheet states
for f in ohana-note/Views/*.swift; do
  count=$(grep -c "@State.*showing.*Sheet\|@State.*show.*Sheet" "$f" 2>/dev/null || echo 0)
  if [ "$count" -gt 1 ]; then echo "$f: $count sheet states"; fi
done
```

---

Run this audit now and report findings.
