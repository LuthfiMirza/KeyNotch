#!/bin/bash
# Builds and runs ClaudeKeychainTests against a throwaway keychain with a fake secret.
set -eu
cd "$(dirname "$0")/.."
out=$(mktemp -d)
trap 'security delete-keychain "$out/test.keychain-db" 2>/dev/null || true; rm -rf "$out"' EXIT
swiftc -target "$(uname -m)-apple-macos12.0" -parse-as-library $(find Sources -name '*.swift' ! -name main.swift) \
    Tests/ClaudeKeychainTests.swift -o "$out/ClaudeKeychainTests"
security create-keychain -p test "$out/test.keychain-db"
security add-generic-password -s keynotch-test-item -a test -w fake -T "" "$out/test.keychain-db"
"$out/ClaudeKeychainTests" "$out/test.keychain-db"
