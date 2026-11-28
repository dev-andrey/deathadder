# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Menu bar app for one mouse only: Razer DeathAdder Elite (1532:005C), arm64, macOS 14+. Keep it that way: no other models, no Intel, no dependencies.

## Commands

- `swift build --arch arm64` / `swift test` (report-encoding golden tests, no hardware needed)
- `swift test --filter ReportTests/testDPIIsBigEndianAndClamped` for a single test
- `scripts/bundle.sh` builds the signed `DeathAdder.app` (needed for `LSUIElement` and `SMAppService` launch-at-login; `swift run` works for quick UI checks but login items won't)

## Layout

- `Sources/CRazerUSB`: the only C. IOKit `IOUSBDeviceInterface` open/transfer/close plus attach/detach notifications. It is C because the COM plugin interface is awkward from Swift.
- `Sources/DeathAdderKit`: `Report` (90-byte frame, CRC, one constructor per command) and `Mouse` (typed API, throws on non-OK status), plus `MouseWatcher`. New mouse commands go here as a `Report` constructor, a `Mouse` method and a golden test.
- `Sources/DeathAdder`: SwiftUI `MenuBarExtra`. `AppModel.profile` is the single source of truth. Its `didSet` saves to UserDefaults and writes only the fields that changed (`push(changedFrom:)`). On attach or wake the whole profile is pushed. On the first connect with no saved profile, DPI, poll rate and brightness are read from the device instead.

App icon: `Resources/AppIcon.icon` is an Icon Composer bundle (background and mouse layers plus `icon.json`), compiled by `actool` in `bundle.sh`. Don't replace it with an `.icns` or asset-catalog PNG: macOS 26+ draws those on a gray plate. `actool` needs absolute paths for `.icon` input and output. To see the icon the way macOS draws it, use `NSWorkspace.shared.icon(forFile:)`.

The protocol reference is the table in README.md. The original per-device logic is in razer-macos `librazermacos/src/lib/razermouse_driver.c` (cases for `USB_DEVICE_ID_RAZER_DEATHADDER_ELITE`).
