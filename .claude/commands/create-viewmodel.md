# Create ViewModel

Create a ViewModel for the specified SwiftUI view following the project's architecture patterns.

## Requirements

1. **State Enum**: Define an explicit `State` enum with cases for:
   - `idle` - Initial state
   - `loading` / `creating` / appropriate action name
   - `success`
   - `error(String)`

2. **Published Properties**:
   - `@Published private(set) var state: State = .idle`
   - `@Published var` for user input fields

3. **Computed Properties**:
   - `canSubmit` / `canCreate` - validation logic
   - `isLoading` - convenience for checking loading state
   - `errorMessage` - extract error from state

4. **Dependencies**:
   - Accept services and modelContext in `init`
   - NO `@EnvironmentObject` or `@Environment` in ViewModel

5. **Main Action Method**:
   - `func actionName() async -> Bool`
   - Returns true on success, false on failure
   - Updates state throughout the operation

6. **Reset Method**:
   - `func reset()` to clear state for reuse

## Output

1. Complete ViewModel code following the pattern in `.claude/config/architecture-patterns.md`
2. Updates needed for the corresponding View to use the ViewModel
3. Test file skeleton for the ViewModel

## Example Usage

```
/create-viewmodel TodoEditView
```

This will create `TodoEditViewModel.swift` with proper state management.

## Reference

See `.claude/config/architecture-patterns.md` for the complete ViewModel template.

---

**View to create ViewModel for**: $ARGUMENTS
