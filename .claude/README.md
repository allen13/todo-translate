# Claude Code Configuration

This directory contains configuration files and hooks for maintaining code quality in the Ohana Note project.

## Directory Structure

```
.claude/
├── hooks/               # Automated quality check scripts
│   ├── post-agent.sh   # Runs automatically after Claude Code completes tasks
│   ├── validate.sh     # Optional comprehensive validation (run manually)
│   └── test-coverage.sh # Verifies test coverage
└── config/             # Style guides and testing documentation
    ├── swift-style.md  # Swift coding standards
    └── testing-guide.md # Unit testing patterns
```

## Hooks

### post-agent.sh

**Runs automatically after Claude Code completes a task.**

Validates code quality without blocking workflow:

- SwiftLint compliance
- CloudKit compatibility (optional relationships, default values)
- Translation pattern adherence
- Safety checks (no force unwraps)

**When it runs**:

- Automatically triggered by Claude Code after task completion
- Provides immediate feedback on code quality
- Non-blocking: Developer reviews results and decides next steps

**Exit codes**:

- 0: All checks passed
- 1: Issues found (review and fix before committing)

### validate.sh

**Optional comprehensive validation (run manually by developer)**

Same checks as post-agent.sh, but developer-initiated:

- Use when you want to validate code before committing
- Run after making manual changes
- Run before submitting pull requests

**Usage**:

```bash
.claude/hooks/validate.sh
```

**Exit codes**:

- 0: All checks passed
- 1: Failed checks, fix before committing

### test-coverage.sh

Ensures adequate test coverage:

- Runs all unit tests
- Checks for missing test files
- Verifies critical files have tests
- Validates FoundationModels mocking

**Usage**:

```bash
.claude/hooks/test-coverage.sh
```

**Coverage requirements**:

- Models: 100%
- Services: 80%+
- Overall: 70%+ minimum

## Configuration Files

### swift-style.md

Complete style guide covering:

- CloudKit-specific rules
- Translation pattern requirements
- Naming conventions
- FoundationModels patterns
- Anti-patterns to avoid
- Code review checklist

**Key rules**:

- All `@Model` classes must be `final`
- All properties have defaults or are optional
- All relationships are optional
- Translation methods follow pattern: `title(for:)`, `setTitle(_:for:)`

### testing-guide.md

Comprehensive testing patterns:

- Model testing (100% coverage required)
- Service testing with mocked FoundationModels
- Swift Data integration tests
- Test utilities and factories
- Testing checklist

**Test structure**:

- All models in `Models/` must have corresponding `*Tests.swift`
- All services in `Services/` must have corresponding `*Tests.swift`
- Use in-memory ModelContext for tests
- Mock FoundationModels Session for AI tests

## Hook Workflow

### Automated Workflow (Recommended)

1. **Claude Code completes a task**
2. **post-agent.sh runs automatically** - provides immediate quality feedback
3. **Developer reviews results** - checks code changes and validation output
4. **Developer optionally runs additional checks**:
   ```bash
   .claude/hooks/validate.sh       # Comprehensive validation
   .claude/hooks/test-coverage.sh  # Test coverage check
   ```
5. **Developer manually commits when satisfied**:
   ```bash
   git add .
   git commit -m "Your message"
   git push
   ```

### Manual Validation (Optional)

Run hooks manually anytime:

```bash
# Comprehensive quality checks
.claude/hooks/validate.sh

# Test coverage verification
.claude/hooks/test-coverage.sh
```

### Setup

Make hooks executable:

```bash
chmod +x .claude/hooks/*.sh
```

**Note**: The post-agent.sh hook is automatically triggered by Claude Code. You do not need to install it as a git hook.

## SwiftLint Integration

SwiftLint configuration (`.swiftlint.yml` in root) includes:

**Custom rules**:

- `cloudkit_optional_relationship`: Ensures relationships are optional
- `cloudkit_default_value`: Checks for default values
- `model_final_class`: Enforces `final` on `@Model` classes
- `translation_method_naming`: Validates translation method names

**Force rules** (errors):

- No force casts
- No force try
- No force unwraps
- No implicitly unwrapped optionals

**Install SwiftLint**:

```bash
brew install swiftlint
```

**Run SwiftLint**:

```bash
# Lint all files
swiftlint lint --config .swiftlint.yml

# Auto-fix issues
swiftlint --fix --config .swiftlint.yml

# Lint specific file
swiftlint lint --path ohana-note/Models/TodoItem.swift
```

## CI/CD Integration

These hooks and checks should be integrated into:

1. **Pre-push** (optional git hook): Run `.claude/hooks/validate.sh`
2. **CI Pipeline**: Run `.claude/hooks/validate.sh` + `.claude/hooks/test-coverage.sh`
3. **CI Pipeline**: Generate coverage reports
4. **Pull Requests**: Require passing checks before merge

**Note**: post-agent.sh is for local Claude Code workflow only, not for CI/CD.

## Bypassing Hooks

**Only in emergencies**:

```bash
# Skip pre-commit hook (NOT RECOMMENDED)
git commit --no-verify -m "Emergency fix"
```

Always fix issues properly instead of bypassing.

## Updating Hooks

When updating hooks:

1. Edit files in `.claude/hooks/`
2. Test manually: `.claude/hooks/pre-commit.sh`
3. Ensure executable: `chmod +x .claude/hooks/*.sh`
4. Update documentation if behavior changes
5. Notify team of changes

## Quick Reference

```bash
# Check code quality (manual)
.claude/hooks/validate.sh

# Run tests with coverage
.claude/hooks/test-coverage.sh

# Lint all Swift files
swiftlint lint

# Auto-fix linting issues
swiftlint --fix

# Run specific test
xcodebuild test -scheme ohana-note -only-testing:ohana-noteTests/TodoItemTests

# View style guide
cat .claude/config/swift-style.md

# View testing guide
cat .claude/config/testing-guide.md
```

## Questions?

Refer to:

- **CLAUDE.md**: Project overview and architecture
- **PLAN.md**: Implementation phases
- **.claude/config/swift-style.md**: Detailed style rules
- **.claude/config/testing-guide.md**: Testing patterns
