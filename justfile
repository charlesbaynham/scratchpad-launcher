app_id := "app.scratchpad.launcher.debug"
activity := "app.olauncher.MainActivity"

# Assemble debug APK
build:
    ./gradlew assembleDebug

# Run unit tests (fast, no device/emulator needed)
test:
    ./gradlew testDebugUnitTest

# Android lint
lint:
    ./gradlew lintDebug

# Install debug build on connected device/emulator and launch it
run:
    ./gradlew installDebug
    adb shell am start -n "{{app_id}}/{{activity}}"

# Remove build outputs
clean:
    ./gradlew clean

# Fetches by URL on purpose: with no upstream remote, nothing can be pushed there by accident.
# Merge the latest upstream changes into the current branch
sync-upstream:
    git fetch --no-tags https://github.com/mstcgalis/scratchpad-launcher.git main
    git merge --no-edit FETCH_HEAD
