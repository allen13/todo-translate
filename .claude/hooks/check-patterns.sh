#!/bin/bash
# check-patterns.sh - Check for architecture anti-patterns
#
# This script validates that code follows the architecture patterns
# defined in CLAUDE.md and .claude/config/architecture-patterns.md

set -e

# Colors for output
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}======================================${NC}"
echo -e "${BLUE}  Architecture Pattern Checker${NC}"
echo -e "${BLUE}======================================${NC}"
echo ""

ISSUES=0
WARNINGS=0

# Get the project root directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$PROJECT_ROOT"

# Check for multiple sheet @State booleans in same file
echo -e "${BLUE}Checking sheet presentation patterns...${NC}"
for file in ohana-note/Views/*.swift; do
    if [ -f "$file" ]; then
        SHEET_STATES=$(grep -c "@State.*showing.*Sheet\|@State.*show.*Sheet\|@State private var selected.*:" "$file" 2>/dev/null || echo "0")
        # Trim whitespace and ensure it's a number
        SHEET_STATES=$(echo "$SHEET_STATES" | tr -d '[:space:]')
        if [ -n "$SHEET_STATES" ] && [ "$SHEET_STATES" -gt 2 ] 2>/dev/null; then
            echo -e "${YELLOW}WARNING: $(basename "$file") has $SHEET_STATES potential sheet state variables${NC}"
            echo -e "  Consider using SheetDestination enum pattern"
            WARNINGS=$((WARNINGS + 1))
        fi
    fi
done

# Check for Task.sleep in Views
echo ""
echo -e "${BLUE}Checking for arbitrary delays in Views...${NC}"
SLEEP_MATCHES=$(grep -rn "Task.sleep" ohana-note/Views/ 2>/dev/null || true)
if [ -n "$SLEEP_MATCHES" ]; then
    echo -e "${RED}ERROR: Found Task.sleep() in Views - use completion callbacks instead${NC}"
    echo "$SLEEP_MATCHES" | while read -r line; do
        echo -e "  ${RED}$line${NC}"
    done
    ISSUES=$((ISSUES + 1))
else
    echo -e "${GREEN}No Task.sleep() found in Views${NC}"
fi

# Check for try? without context (silent error swallowing)
echo ""
echo -e "${BLUE}Checking error handling patterns...${NC}"
TRY_SILENT=$(grep -rn "try?" ohana-note/ --include="*.swift" 2>/dev/null | grep -v "Test" | grep -v "Preview" | grep -v "saveWithResult" | grep -v "Task.sleep" || true)
TRY_COUNT=$(echo "$TRY_SILENT" | grep -c "try?" 2>/dev/null || echo "0")
TRY_COUNT=$(echo "$TRY_COUNT" | tr -d '[:space:]')
if [ -n "$TRY_COUNT" ] && [ "$TRY_COUNT" -gt 0 ] 2>/dev/null; then
    echo -e "${YELLOW}WARNING: Found $TRY_COUNT silent try? calls - consider using saveWithResult() or explicit error handling${NC}"
    echo "$TRY_SILENT" | head -5 | while read -r line; do
        if [ -n "$line" ]; then
            echo -e "  ${YELLOW}$line${NC}"
        fi
    done
    if [ "$TRY_COUNT" -gt 5 ]; then
        echo -e "  ${YELLOW}... and $((TRY_COUNT - 5)) more${NC}"
    fi
    WARNINGS=$((WARNINGS + 1))
else
    echo -e "${GREEN}No problematic try? calls found${NC}"
fi

# Check for direct service calls in Views (looking for Task { try await in Views)
echo ""
echo -e "${BLUE}Checking for direct service calls in Views...${NC}"
DIRECT_CALLS=0
for file in ohana-note/Views/*.swift; do
    if [ -f "$file" ]; then
        # Skip files that have ViewModel
        if grep -q "StateObject.*ViewModel\|ObservedObject.*ViewModel" "$file" 2>/dev/null; then
            continue
        fi

        # Check for direct async service calls
        if grep -q "Task {" "$file" 2>/dev/null && grep -q "try await.*Service\|try await todoService\|try await cloudKitManager" "$file" 2>/dev/null; then
            echo -e "${YELLOW}WARNING: $(basename "$file") may have direct service calls - consider using ViewModel${NC}"
            DIRECT_CALLS=$((DIRECT_CALLS + 1))
        fi
    fi
done
if [ "$DIRECT_CALLS" -eq 0 ]; then
    echo -e "${GREEN}No direct service calls found in Views${NC}"
else
    WARNINGS=$((WARNINGS + 1))
fi

# Check for @Environment(\.dismiss) in views with async operations
echo ""
echo -e "${BLUE}Checking dismiss patterns...${NC}"
DISMISS_ISSUES=0
for file in ohana-note/Views/*.swift; do
    if [ -f "$file" ]; then
        if grep -q "@Environment(\\.dismiss)" "$file" 2>/dev/null && grep -q "Task {" "$file" 2>/dev/null; then
            # Check if they also have onComplete callback
            if ! grep -q "onComplete\|var onComplete" "$file" 2>/dev/null; then
                echo -e "${YELLOW}WARNING: $(basename "$file") uses dismiss with async - consider onComplete callback${NC}"
                DISMISS_ISSUES=$((DISMISS_ISSUES + 1))
            fi
        fi
    fi
done
if [ "$DISMISS_ISSUES" -eq 0 ]; then
    echo -e "${GREEN}Dismiss patterns look good${NC}"
else
    WARNINGS=$((WARNINGS + 1))
fi

# Check that ViewModels use State enum (skip NavigationState which is for navigation)
echo ""
echo -e "${BLUE}Checking ViewModel patterns...${NC}"
VM_ISSUES=0
for file in ohana-note/ViewModels/*.swift; do
    if [ -f "$file" ]; then
        BASENAME=$(basename "$file")
        # Skip NavigationState - it's for navigation, not business logic
        if [ "$BASENAME" = "NavigationState.swift" ]; then
            continue
        fi

        if ! grep -q "enum State" "$file" 2>/dev/null; then
            echo -e "${YELLOW}WARNING: $BASENAME should use explicit State enum${NC}"
            VM_ISSUES=$((VM_ISSUES + 1))
        fi

        if ! grep -q "@Published private(set) var state" "$file" 2>/dev/null; then
            echo -e "${YELLOW}WARNING: $BASENAME should have @Published private(set) var state${NC}"
            VM_ISSUES=$((VM_ISSUES + 1))
        fi
    fi
done
if [ "$VM_ISSUES" -eq 0 ]; then
    echo -e "${GREEN}ViewModel patterns look good${NC}"
else
    WARNINGS=$((WARNINGS + 1))
fi

# Summary
echo ""
echo -e "${BLUE}======================================${NC}"
echo -e "${BLUE}  Summary${NC}"
echo -e "${BLUE}======================================${NC}"

if [ $ISSUES -gt 0 ]; then
    echo -e "${RED}Errors: $ISSUES${NC}"
fi

if [ $WARNINGS -gt 0 ]; then
    echo -e "${YELLOW}Warnings: $WARNINGS${NC}"
fi

if [ $ISSUES -eq 0 ] && [ $WARNINGS -eq 0 ]; then
    echo -e "${GREEN}All pattern checks passed!${NC}"
fi

echo ""

# Exit with error if there are issues (not warnings)
if [ $ISSUES -gt 0 ]; then
    echo -e "${RED}Please fix the errors above before continuing.${NC}"
    exit 1
fi

exit 0
