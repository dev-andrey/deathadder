# DeathAdder

Website and install guide: https://dev-andrey.github.io/deathadder/

Tiny native macOS menu bar app for the **Razer DeathAdder Elite** (USB `1532:005C`), Apple Silicon only (macOS 14+).

- DPI 100–16000 with saved presets
- Polling rate 125 / 500 / 1000 Hz
- Logo and scroll wheel: off, static, spectrum, breathe (random / one / two colors), reactive; brightness per LED
- Settings re-applied when the mouse is plugged in and when the Mac wakes; launch at login

## Install

Download `DeathAdder.zip` from [Releases](https://github.com/dev-andrey/deathadder/releases), unzip, and move `DeathAdder.app` to `/Applications`.
The app is ad-hoc signed, not notarized, so macOS blocks the first launch. Allow it in System Settings → Privacy & Security → Open Anyway, or run:

```sh
xattr -dr com.apple.quarantine /Applications/DeathAdder.app
```

## Build

```sh
swift test
scripts/bundle.sh   # -> DeathAdder.app
open DeathAdder.app
```

Move `DeathAdder.app` to `/Applications` before enabling "Launch at login". Quit any other Razer tool (e.g. razer-macos) first, since it can hold the device open.

## Protocol

Razer 90-byte reports sent as HID feature reports over EP0 control transfers
(`SET_REPORT` 0x21/0x09, then after 600 µs `GET_REPORT` 0xA1/0x01; `wValue` 0x0300, `wIndex` 0).
Layout: `status, tid, 0, 0, 0, size, class, cmd, args[80], crc = XOR(bytes 2..87), 0`. Reply status 0x02 = OK, 0x01 = busy.

| Function | tid | class/cmd/size | args |
|---|---|---|---|
| Effect | 3F | 0F/02/06–0C | `01 led effect …` (`Report.effect`) |
| Brightness get/set | 3F | 0F/84·04/03 | `01 led [0–255]` |
| Poll rate get/set | 3F | 00/85·05/01 | `01`=1000, `02`=500, `08`=125 Hz |
| DPI get/set | FF | 04/85·05/07 | `01 XH XL YH YL 00 00` |

LEDs: scroll `0x01`, logo `0x04`. Ported from [openrazer](https://github.com/openrazer/openrazer) via razer-macos/librazermacos.

## License

GPL-2.0 (see `LICENSE`), since the USB transport and protocol handling are derived from
[openrazer](https://github.com/openrazer/openrazer) and [razer-macos](https://github.com/1kc/razer-macos), both GPL-2.0.

Not affiliated with or endorsed by Razer Inc. Razer and DeathAdder are trademarks of Razer Inc.
