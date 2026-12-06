#!/bin/bash
set -eu
cd "$(dirname "$0")/../../.."
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
cat > "$out/main.swift" <<'SWIFT'
import Cocoa
import SwiftUI

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)
SettingsNavigationState.shared.selectedSection = .shortcuts
for section in SettingsSection.allCases {
    precondition(!section.searchTitles.isEmpty && Set(section.searchTitles).count == section.searchTitles.count)
}
precondition(SettingsSection.aiDev.matches("KEYCHAIN") == ["Kuota Claude langsung melalui Keychain"])
precondition(SettingsSection.permissions.matches("tak ditemukan").isEmpty)
let dark = CommandLine.arguments[1] == "dark"
let card = CommandLine.arguments[2] == "card"
app.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
let rect = NSRect(x: 0, y: 0, width: card ? 420 : 700, height: card ? 225 : 490)
let window = NSWindow(contentRect: rect, styleMask: [.borderless], backing: .buffered, defer: false)
let fixture = AgentSettingsCard(health: .partial, detail: "Sebagian hook belum terpasang.", feedback: nil, nineRouterStatus: ("Perlu login", .orange), test: {}, confirmInstall: {}, confirmUninstall: {}, login: {}, dashboard: {})
let root = card ? AnyView(fixture.padding(8)) : AnyView(SettingsRootView())
let host = NSHostingView(rootView: root.environment(\.colorScheme, dark ? .dark : .light))
window.contentView = host
host.frame = rect
RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.2))
host.layoutSubtreeIfNeeded()
host.displayIfNeeded()
let bitmap = host.bitmapImageRepForCachingDisplay(in: rect)!
host.cacheDisplay(in: rect, to: bitmap)
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[3]))
SWIFT
swiftc -target "$(uname -m)-apple-macos12.0" $(find Sources -name '*.swift' ! -name main.swift) "$out/main.swift" -o "$out/check"
for mode in dark light; do
    "$out/check" "$mode" shortcuts "docs/qa/settings/after-$mode.png"
    "$out/check" "$mode" card "docs/qa/settings/ai-$mode.png"
done
