#!/bin/sh
#  ci_post_clone.sh
#  Runs only in Xcode Cloud, straight after it clones the repository.
#  It changes the temporary cloud copy only. Nothing is committed back.
#
#  The GitHub Actions browser build does not use this file; Fastlane does the
#  same jobs there.

set -eu

cd "${CI_PRIMARY_REPOSITORY_PATH}"
PROJECT="Trio.xcodeproj/project.pbxproj"

# 1. Team ID.
# Config.xcconfig ships with DEVELOPER_TEAM = ##TEAM_ID##, and the bundle IDs
# and app group are built from it. Fastlane fills it in on GitHub; here we use
# the team Xcode Cloud is building for. Config.xcconfig already includes this
# optional override file.
echo "DEVELOPER_TEAM = ${CI_TEAM_ID}" > ConfigOverride.xcconfig
echo "ci_post_clone: wrote ConfigOverride.xcconfig for team ${CI_TEAM_ID}"

# 2. Version numbers.
# The watch app, complication, Live Activity and test targets hard-code
# MARKETING_VERSION = 1.0 and CURRENT_PROJECT_VERSION = 1, while the app uses
# Config.xcconfig. Xcode Cloud has rejected Trio for this mismatch before
# (nightscout/Trio#699), so point every target at Config.xcconfig.
perl -pi -e 's/MARKETING_VERSION = 1\.0;/MARKETING_VERSION = "\$(APP_VERSION)";/g; s/CURRENT_PROJECT_VERSION = 1;/CURRENT_PROJECT_VERSION = "\$(APP_BUILD_NUMBER)";/g' "${PROJECT}"
echo "ci_post_clone: aligned extension version numbers with Config.xcconfig"

# 3. CI-only skips.
# SwiftFormat and the Crashlytics dSYM upload skip themselves when CI = "true"
# (GitHub's value). Xcode Cloud sets CI = TRUE, and may not pass it to build
# phases at all, so switch both skips on unconditionally for the cloud copy.
perl -pi -e 's/^if \[ "\$CI" = "true" \]; then$/if true; then/' scripts/swiftformat.sh
perl -pi -e 's/if \[ \\"\$CI\\" = \\"true\\" \]; then echo \\"CI detected - skipping Crashlytics/if true; then echo \\"CI detected - skipping Crashlytics/' "${PROJECT}"
grep -q '^if true; then$' scripts/swiftformat.sh || { echo "ci_post_clone: SwiftFormat skip not applied" >&2; exit 1; }
grep -q 'if true; then echo \\"CI detected - skipping Crashlytics' "${PROJECT}" || { echo "ci_post_clone: Crashlytics skip not applied" >&2; exit 1; }
echo "ci_post_clone: SwiftFormat and Crashlytics upload will be skipped"
