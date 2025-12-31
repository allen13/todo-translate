#!/bin/bash
# Post-agent completion hook for Ohana Note
# Runs after Claude Code completes a task to validate code quality

set -e

echo "🤖 Post-Agent Validation"
echo "========================"
echo ""
echo "Running quality checks after agent completion..."
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

EXIT_CODE=0

# Build verification - catch compilation errors early
echo -e "${BLUE}🔨 Running build verification...${NC}"

# Find first available iOS simulator
SIMULATOR=$(xcrun simctl list devices available | grep -E "iPhone.*\(" | head -1 | sed 's/.*(\([^)]*\)).*/\1/')

if [ -n "$SIMULATOR" ]; then
    BUILD_OUTPUT=$(xcodebuild -project ohana-note.xcodeproj -scheme ohana-note \
        -destination "platform=iOS Simulator,id=$SIMULATOR" \
        -quiet build 2>&1)
    BUILD_RESULT=$?

    if [ $BUILD_RESULT -eq 0 ]; then
        echo -e "${GREEN}✅ Build succeeded${NC}"
    else
        echo -e "${RED}❌ Build failed!${NC}"
        echo ""
        # Show only error lines for clarity
        echo "$BUILD_OUTPUT" | grep -E "error:" | head -20
        echo ""
        EXIT_CODE=1
    fi
else
    echo -e "${YELLOW}⚠️  No iOS Simulator found. Skipping build check.${NC}"
fi
echo ""

# Check if SwiftLint is installed
if ! command -v swiftlint &> /dev/null; then
    echo -e "${YELLOW}⚠️  SwiftLint not installed. Install with: brew install swiftlint${NC}"
    echo "Skipping lint checks..."
    echo ""
else
    echo -e "${BLUE}📝 Running SwiftLint...${NC}"
    if swiftlint lint --quiet --config .swiftlint.yml; then
        echo -e "${GREEN}✅ SwiftLint passed${NC}"
    else
        echo -e "${RED}❌ SwiftLint found issues.${NC}"
        EXIT_CODE=1
    fi
    echo ""
fi

# Check for CloudKit compatibility issues
echo -e "${BLUE}☁️  Checking CloudKit compatibility...${NC}"

# Check for @Model classes without final keyword
if grep -r "@Model" ohana-note/Models/ 2>/dev/null | grep -v "final class" | grep "class" > /dev/null; then
    echo -e "${YELLOW}⚠️  Found @Model classes not marked as final${NC}"
fi

# Check for Info.plist requirements
if ! grep -q "CKSharingSupported" ohana-note/Info.plist 2>/dev/null; then
    echo -e "${RED}❌ Info.plist missing CKSharingSupported key${NC}"
    EXIT_CODE=1
else
    echo -e "${GREEN}✅ CloudKit configuration verified${NC}"
fi
echo ""

# Check for translation pattern compliance
echo -e "${BLUE}🌍 Checking translation patterns...${NC}"

# Ensure all @Model classes with translations have accessor methods
MISSING_ACCESSORS=""
for model in ohana-note/Models/*.swift; do
    if [ -f "$model" ]; then
        if grep -q "titleEN\|titleZH" "$model"; then
            if ! grep -q "func title(for language:" "$model"; then
                MISSING_ACCESSORS="$MISSING_ACCESSORS $(basename "$model")"
            fi
        fi
    fi
done

if [ -n "$MISSING_ACCESSORS" ]; then
    echo -e "${YELLOW}⚠️  Missing translation accessors in:${NC}"
    for file in $MISSING_ACCESSORS; do
        echo "   - $file"
    done
else
    echo -e "${GREEN}✅ Translation patterns verified${NC}"
fi
echo ""

# Check for force unwraps in production code
echo -e "${BLUE}🔒 Checking for unsafe code patterns...${NC}"

FORCE_UNWRAPS=$(grep -r "!" ohana-note/ --include="*.swift" 2>/dev/null | \
    grep -v "// swiftlint:disable:next force_unwrapping" | \
    grep -v "Test" | \
    grep -E "!\s*(\)|\.|\[)" | \
    wc -l | xargs)

if [ "$FORCE_UNWRAPS" -gt 0 ]; then
    echo -e "${YELLOW}⚠️  Found $FORCE_UNWRAPS potential force unwrap(s) in production code${NC}"
    echo "   Consider using optional binding instead"
else
    echo -e "${GREEN}✅ No unsafe patterns detected${NC}"
fi
echo ""

# Summary
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
if [ $EXIT_CODE -eq 0 ]; then
    echo -e "${GREEN}✅ All post-agent checks passed!${NC}"
    echo ""
    echo "Code quality validated. Ready for developer review."
    echo ""
    echo -e "${BLUE}📋 Next Steps for Developer:${NC}"
    echo "1. Review all code changes"
    echo "2. Test on physical device (if applicable)"
    echo "3. Test with mother-in-law (for UI/translations)"
    echo "4. Run tests: .claude/hooks/test-coverage.sh"
    echo "5. Manually commit when satisfied"
    echo ""
    echo "   ${BLUE}git add .${NC}"
    echo "   ${BLUE}git status${NC}  # Review what will be committed"
    echo "   ${BLUE}git commit -m \"Your descriptive message\"${NC}"
else
    echo -e "${RED}❌ Post-agent validation found issues${NC}"
    echo ""
    echo "Please fix the issues above before proceeding."
    echo ""
    echo -e "${YELLOW}Note: This is informational. Developer decides next steps.${NC}"
fi
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

exit $EXIT_CODE
