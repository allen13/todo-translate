# Fix Sheet State

Refactor the specified view to use the `SheetDestination` pattern instead of multiple `@State` booleans.

## Steps

1. **Identify Sheet States**
   Find all `@State` variables used for sheet presentation:
   - `@State private var showingXSheet = false`
   - `@State private var selectedItem: Item?`
   - Any `.sheet(isPresented:)` or `.sheet(item:)` modifiers

2. **Create/Update SheetDestination**
   Add cases to `SheetDestination` enum in `ViewModels/NavigationState.swift`:
   ```swift
   enum SheetDestination: Identifiable, Equatable {
       case existingCase1
       case existingCase2
       case newCaseForThisView(AssociatedData?)
       // ...
   }
   ```

3. **Replace State Variables**
   Remove multiple `@State` booleans and replace with:
   ```swift
   @StateObject private var navigationState = NavigationState()
   ```
   Or if NavigationState is passed from parent:
   ```swift
   @ObservedObject var navigationState: NavigationState
   ```

4. **Update Sheet Modifier**
   Replace multiple `.sheet()` modifiers with single:
   ```swift
   .sheet(item: $navigationState.activeSheet) { destination in
       switch destination {
       case .case1:
           View1(onComplete: { navigationState.dismiss() })
       case .case2(let data):
           View2(data: data, onComplete: { navigationState.dismiss() })
       }
   }
   ```

5. **Update Actions**
   Replace `showingXSheet = true` with:
   ```swift
   navigationState.present(.caseX)
   ```

## Output

1. Updated `NavigationState.swift` with new cases (if needed)
2. Refactored view code
3. List of other views that may need updating due to the change

## Reference

See `CLAUDE.md` Architecture Patterns section for the complete pattern.

---

**View to refactor**: $ARGUMENTS
