#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -f "$tmp/Virtual.o" "$tmp/layout"; rmdir "$tmp"' EXIT
xcrun clang -fobjc-arc -c Sources/Virtual.m -o "$tmp/Virtual.o"
xcrun swiftc -swift-version 5 -import-objc-header Sources/Virtual.h Sources/Desktop.swift Tests/Layout.swift "$tmp/Virtual.o" -o "$tmp/layout"
"$tmp/layout"
