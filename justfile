# Common tasks. Run `just` to list them.
# Needs mise (https://mise.jdx.dev) for the pinned tools; Xcode comes from the App Store.

simulator := env("ARRIVATO_SIMULATOR", "iPhone 18 Pro")
derived := "DerivedData"

# List the tasks.
default:
    @just --list

# Install the pinned tools and the git hooks.
setup:
    mise install
    mise exec -- lefthook install

# Build the app for the simulator.
build:
    xcodebuild build -project Arrivato.xcodeproj -scheme Arrivato \
        -destination 'platform=iOS Simulator,name={{simulator}}' \
        -derivedDataPath {{derived}} CODE_SIGNING_ALLOWED=NO

# Run the unit and integration tests (random order, with coverage).
test:
    rm -rf {{derived}}/TestResults.xcresult
    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato -testPlan Arrivato \
        -destination 'platform=iOS Simulator,name={{simulator}}' \
        -derivedDataPath {{derived}} -resultBundlePath {{derived}}/TestResults.xcresult \
        CODE_SIGNING_ALLOWED=NO

# Show the line coverage of the last `just test`.
coverage:
    scripts/coverage-summary.py {{derived}}/TestResults.xcresult

# Run the UI tests. They drive the app in the simulator and take a few minutes.
test-ui:
    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato -testPlan ArrivatoUI \
        -destination 'platform=iOS Simulator,name={{simulator}}' \
        -derivedDataPath {{derived}} CODE_SIGNING_ALLOWED=NO

# Check formatting, the project file and the workflows.
lint:
    xcrun swift-format lint --strict --recursive --configuration .swift-format Arrivato ArrivatoTests ArrivatoUITests
    xcrun xcprojformatter Arrivato.xcodeproj | diff - Arrivato.xcodeproj/project.xcproj
    mise exec -- actionlint
    mise exec -- zizmor --offline --no-progress .

# Format the Swift sources in place.
format:
    xcrun swift-format format --in-place --recursive --configuration .swift-format Arrivato ArrivatoTests ArrivatoUITests

# Scan the whole history for secrets.
scan-secrets:
    mise exec -- betterleaks git . --no-banner --redact

# The CI checks that can run on this Mac. CI also checks the commits of a pull request.
ci: lint scan-secrets test test-ui

# Report which GitHub repository settings differ from the intended ones.
settings-check:
    scripts/github-settings.py --check

# Apply the intended GitHub repository settings (needs owner rights).
settings-apply:
    scripts/github-settings.py --apply
