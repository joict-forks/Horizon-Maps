#!/usr/bin/env bash
# gradle.sh <arguments>: runs the Gradle version upstream builds with (.github/workflows/build.yml).
# Upstream has no wrapper, and its Android plugin does not run on the runner's newer Gradle.
set -euo pipefail
version=8.14.4
sha256=f1771298a70f6db5a29daf62378c4e18a17fc33c9ba6b14362e0cdf40610380d
home="${RUNNER_TEMP:?}/gradle-$version"
if [ ! -x "$home/bin/gradle" ]; then
  zip="$RUNNER_TEMP/gradle-$version-bin.zip"
  curl -fsSL --retry 3 -o "$zip" "https://services.gradle.org/distributions/gradle-$version-bin.zip"
  echo "$sha256  $zip" | sha256sum -c - >&2
  unzip -q "$zip" -d "$RUNNER_TEMP"
fi
exec "$home/bin/gradle" "$@"
