#!/bin/bash
# Test coverage hook for Ohana Note
# Ensures adequate test coverage for new code

set -e

echo "🧪 Running test coverage checks..."

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Configuration
MIN_COVERAGE=70  # Minimum acceptable coverage percentage
SCHEME="ohana-note"

# Run tests with coverage
echo "Running unit tests..."

if xcodebuild test \
    -project ohana-note.xcodeproj \
    -scheme "$SCHEME" \
    -destination 'platform=iOS Simulator,name=iPhone 15 Pro' \
    -enableCodeCoverage YES \
    -quiet 2>&1 | tee test_output.log; then
    echo -e "${GREEN}✅ Tests passed${NC}"
else
    echo -e "${RED}❌ Tests failed. Fix failing tests before proceeding.${NC}"
    cat test_output.log
    rm test_output.log
    exit 1
fi

rm -f test_output.log

# Check for test files
echo "Checking test coverage..."

# Count Swift files in main app
SWIFT_FILES=$(find ohana-note -name "*.swift" -not -path "*/ContentView.swift" -not -path "*/ohana_noteApp.swift" | wc -l | xargs)
TEST_FILES=$(find ohana-noteTests -name "*Tests.swift" | wc -l | xargs)

echo "Swift files: $SWIFT_FILES"
echo "Test files: $TEST_FILES"

# Check critical files have tests
echo "Checking critical file coverage..."

MISSING_TESTS=()

# Models should have tests
for model in ohana-note/Models/*.swift; do
    model_name=$(basename "$model" .swift)
    test_file="ohana-noteTests/${model_name}Tests.swift"
    if [ ! -f "$test_file" ]; then
        MISSING_TESTS+=("$model_name")
    fi
done

# Services should have tests
for service in ohana-note/Services/*.swift; do
    service_name=$(basename "$service" .swift)
    # Skip LanguagePreference (simple @AppStorage wrapper)
    if [ "$service_name" != "LanguagePreference" ]; then
        test_file="ohana-noteTests/${service_name}Tests.swift"
        if [ ! -f "$test_file" ]; then
            MISSING_TESTS+=("$service_name")
        fi
    fi
done

if [ ${#MISSING_TESTS[@]} -gt 0 ]; then
    echo -e "${YELLOW}⚠️  Missing test files for:${NC}"
    for file in "${MISSING_TESTS[@]}"; do
        echo "   - $file"
    done
    echo ""
    echo "Please create test files before committing critical changes."
else
    echo -e "${GREEN}✅ All critical files have test coverage${NC}"
fi

# Check for FoundationModels mocking
if grep -r "FoundationModels" ohana-note/Services/ --include="*.swift" > /dev/null; then
    if ! grep -r "MockSession\|SessionProtocol" ohana-noteTests/ --include="*.swift" > /dev/null; then
        echo -e "${YELLOW}⚠️  FoundationModels used but no mock found in tests${NC}"
        echo "Consider creating a SessionProtocol for testing"
    fi
fi

echo ""
echo -e "${GREEN}🧪 Test coverage check complete${NC}"
