#!/usr/bin/env bash
# test.sh <upstream checkout>: upstream's unit tests, with the ones our patches add.
set -euo pipefail
recipe=$(cd "$(dirname "$0")" && pwd)
cd "$1"
"$recipe/gradle.sh" :app:testPublicReleaseUnitTest --console=plain
