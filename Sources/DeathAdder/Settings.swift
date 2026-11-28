import AppKit
import DeathAdderKit
import ServiceManagement

enum EffectKind: String, Codable, CaseIterable, Identifiable {
    case off = "Off"
    case solid = "Static"
    case spectrum = "Spectrum"
    case breatheRandom = "Breathe (random)"
    case breathe = "Breathe"
    case breatheDual = "Breathe (two colors)"
    case reactive = "Reactive"
    var id: Self { self }
    var colors: Int {
        switch self {
        case .off, .spectrum, .breatheRandom: 0
        case .solid, .breathe, .reactive: 1
        case .breatheDual: 2
        }
    }
}

struct LedState: Codable, Equatable {
    var kind = EffectKind.spectrum
    var color = RGB(0, 255, 0)
    var color2 = RGB(0, 0, 255)
    var speed = 2
    var brightness = 100

    var effect: Effect {
        switch kind {
        case .off: .off
        case .solid: .solid(color)
        case .spectrum: .spectrum
        case .breatheRandom: .breatheRandom
        case .breathe: .breathe(color)
        case .breatheDual: .breatheDual(color, color2)
        case .reactive: .reactive(speed: UInt8(speed), color)
        }
    }
}

struct Profile: Codable, Equatable {
    var dpi = 1600
    var presets = [400, 800, 1600, 3200]
    var pollRate = PollRate.hz1000
    var logo = LedState()
    var scroll = LedState()

    subscript(led: LED) -> LedState {
        get { led == .logo ? logo : scroll }
        set { if led == .logo { logo = newValue } else { scroll = newValue } }
    }
}

@MainActor @Observable
final class AppModel {
    private static let key = "profile"

    /// Every change is saved and the difference is written to the mouse.
    var profile: Profile {
        didSet {
            guard profile != oldValue else { return }
            save()
            if !seeding { push(changedFrom: oldValue) }
        }
    }
    private(set) var connected = false
    private(set) var lastError: String?
    var launchAtLogin = SMAppService.mainApp.status == .enabled {
        didSet {
            do {
                if launchAtLogin { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            } catch {
                lastError = "Login item: \(error.localizedDescription)"
            }
        }
    }

    private var mouse: Mouse?
    private var watcher: MouseWatcher?
    private var seeding = false
    private var hasSavedProfile: Bool

    init() {
        let data = UserDefaults.standard.data(forKey: Self.key)
        let saved = data.flatMap { try? JSONDecoder().decode(Profile.self, from: $0) }
        profile = saved ?? Profile()
        hasSavedProfile = saved != nil

        watcher = MouseWatcher { [weak self] attached in
            MainActor.assumeIsolated { self?.deviceChanged(attached: attached) }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.reconnect(after: 1.0) }
        }
    }

    func addPreset() {
        guard !profile.presets.contains(profile.dpi) else { return }
        profile.presets = (profile.presets + [profile.dpi]).sorted()
    }

    private func deviceChanged(attached: Bool) {
        if attached {
            reconnect(after: 0.5)
        } else {
            mouse = nil
            connected = false
        }
    }

    private func reconnect(after delay: TimeInterval) {
        mouse = nil
        Task {
            try? await Task.sleep(for: .seconds(delay))
            mouse = Mouse.open()
            connected = mouse != nil
            guard let mouse else { return }
            if hasSavedProfile {
                push(changedFrom: nil)
            } else {
                seedFromDevice(mouse)
            }
        }
    }

    /// First run: adopt what the mouse already has instead of overwriting it.
    private func seedFromDevice(_ mouse: Mouse) {
        seeding = true
        defer { seeding = false }
        var p = profile
        if let dpi = try? mouse.dpi(), Mouse.dpiRange.contains(dpi) { p.dpi = dpi }
        if let rate = try? mouse.pollRate() { p.pollRate = rate }
        for led in LED.allCases {
            if let b = try? mouse.brightness(led) { p[led].brightness = b }
        }
        profile = p
        hasSavedProfile = true
        save()
    }

    /// Writes settings that differ from `old`; everything when `old` is nil.
    private func push(changedFrom old: Profile?) {
        guard let mouse else { return }
        let p = profile
        do {
            if old?.dpi != p.dpi { try mouse.setDPI(p.dpi) }
            if old?.pollRate != p.pollRate { try mouse.setPollRate(p.pollRate) }
            for led in LED.allCases {
                if old?[led].effect != p[led].effect { try mouse.setEffect(p[led].effect, led: led) }
                if old?[led].brightness != p[led].brightness { try mouse.setBrightness(p[led].brightness, led: led) }
            }
            lastError = nil
        } catch {
            lastError = "Mouse: \(error)"
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: Self.key)
        }
    }
}
