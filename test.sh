#!/bin/bash
# Usage: ./test.sh [folder]   (with a folder, also draws every screen there as a PNG)
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
SOURCES=$(ls Sources/*.swift | grep -v /main.swift)
# shellcheck disable=SC2086
swiftc -swift-version 5 -target arm64-apple-macos14.0 $SOURCES Tests/*.swift -o build/tests
build/tests "$@"
