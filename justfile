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

# Run the unit tests.
test:
    xcodebuild test -project Arrivato.xcodeproj -scheme Arrivato \
        -destination 'platform=iOS Simulator,name={{simulator}}' \
        -derivedDataPath {{derived}} CODE_SIGNING_ALLOWED=NO

# Check formatting, the project file and the workflows.
lint:
    xcrun swift-format lint --strict --recursive --configuration .swift-format Arrivato ArrivatoTests
    xcrun xcprojformatter Arrivato.xcodeproj | diff - Arrivato.xcodeproj/project.xcproj
    mise exec -- actionlint
    mise exec -- zizmor --offline --no-progress .

# Format the Swift sources in place.
format:
    xcrun swift-format format --in-place --recursive --configuration .swift-format Arrivato ArrivatoTests

# Scan the whole history for secrets.
scan-secrets:
    mise exec -- betterleaks git . --no-banner --redact

# The CI checks that can run on this Mac. CI also checks the commits of a pull request.
ci: lint scan-secrets test

# Report which GitHub repository settings differ from the intended ones.
settings-check:
    scripts/github-settings.py --check

# Apply the intended GitHub repository settings (needs owner rights).
settings-apply:
    scripts/github-settings.py --apply
