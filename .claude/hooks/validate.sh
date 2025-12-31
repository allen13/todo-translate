#!/bin/bash
# Pre-commit hook for Ohana Note
# Runs SwiftLint and basic validation before allowing commits

set -e

echo "🔍 Running pre-commit checks..."

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if SwiftLint is installed
if ! command -v swiftlint &> /dev/null; then
    echo -e "${YELLOW}⚠️  SwiftLint not installed. Install with: brew install swiftlint${NC}"
    echo "Skipping lint checks..."
else
    echo "📝 Running SwiftLint..."
    if swiftlint lint --quiet --config .swiftlint.yml; then
        echo -e "${GREEN}✅ SwiftLint passed${NC}"
    else
        echo -e "${RED}❌ SwiftLint found issues. Please fix before committing.${NC}"
        exit 1
    fi
fi

# Check for CloudKit compatibility issues
echo "☁️  Checking CloudKit compatibility..."

# Check for @Model classes without final keyword
if grep -r "@Model" ohana-note/Models/ | grep -v "final class" | grep "class"; then
    echo -e "${YELLOW}⚠️  Found @Model classes not marked as final${NC}"
fi

# Check for non-optional relationships
if grep -rE "@Relationship.*\n.*var.*:.*\[.*\](?!\?)" ohana-note/Models/; then
    echo -e "${RED}❌ Found non-optional @Relationship properties. All relationships must be optional for CloudKit.${NC}"
    exit 1
fi

# Check for Info.plist requirements
if ! grep -q "CKSharingSupported" ohana-note/Info.plist; then
    echo -e "${RED}❌ Info.plist missing CKSharingSupported key${NC}"
    exit 1
fi

echo -e "${GREEN}✅ CloudKit compatibility checks passed${NC}"

# Check for translation pattern compliance
echo "🌍 Checking translation patterns..."

# Ensure all @Model classes with translations have accessor methods
for model in ohana-note/Models/*.swift; do
    if grep -q "titleEN\|titleZH" "$model"; then
        if ! grep -q "func title(for language:" "$model"; then
            echo -e "${YELLOW}⚠️  $model has translation fields but missing title(for:) accessor${NC}"
        fi
    fi
done

echo -e "${GREEN}✅ Translation pattern checks passed${NC}"

# Check for force unwraps in production code
echo "🔒 Checking for unsafe code patterns..."

if grep -r "!" ohana-note/ --include="*.swift" | grep -v "// swiftlint:disable:next force_unwrapping" | grep -v "Test" | grep -E "!\s*(\)|\.|\[)"; then
    echo -e "${YELLOW}⚠️  Found force unwraps in production code. Consider using optional binding.${NC}"
fi

echo -e "${GREEN}✅ Safety checks passed${NC}"

# Summary
echo ""
echo -e "${GREEN}🎉 All pre-commit checks passed!${NC}"
