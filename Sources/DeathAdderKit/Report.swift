/// Razer 90-byte report: status, transaction id, 2×remaining packets, protocol,
/// data size, command class, command id, 80 argument bytes, CRC, reserved.
public struct Report: Equatable {
    public static let length = 90
    public var bytes: [UInt8]

    public init(bytes: [UInt8]) { self.bytes = bytes }

    public init(tid: UInt8, cls: UInt8, cmd: UInt8, size: UInt8, args: [UInt8] = []) {
        var b = [UInt8](repeating: 0, count: Report.length)
        b[1] = tid
        b[5] = size
        b[6] = cls
        b[7] = cmd
        b.replaceSubrange(8..<8 + args.count, with: args)
        b[88] = b[2..<88].reduce(0, ^)
        bytes = b
    }

    public var status: UInt8 { bytes[0] }
    public var args: ArraySlice<UInt8> { bytes[8..<88] }
}

public enum LED: UInt8, Codable, CaseIterable {
    case scroll = 0x01
    case logo = 0x04
}

public struct RGB: Codable, Hashable {
    public var r, g, b: UInt8
    public init(_ r: UInt8, _ g: UInt8, _ b: UInt8) { (self.r, self.g, self.b) = (r, g, b) }
    var bytes: [UInt8] { [r, g, b] }
}

public enum Effect: Hashable {
    case off
    case solid(RGB)
    case spectrum
    case breatheRandom
    case breathe(RGB)
    case breatheDual(RGB, RGB)
    /// speed 1 (short) ... 4 (long)
    case reactive(speed: UInt8, RGB)
}

public enum PollRate: Int, Codable, CaseIterable {
    case hz125 = 125, hz500 = 500, hz1000 = 1000

    var code: UInt8 {
        switch self {
        case .hz125: 0x08
        case .hz500: 0x02
        case .hz1000: 0x01
        }
    }

    init?(code: UInt8) {
        guard let rate = Self.allCases.first(where: { $0.code == code }) else { return nil }
        self = rate
    }
}

/// Commands used by the DeathAdder Elite (mirrors openrazer's razermouse_driver for 0x005C).
public extension Report {
    private static let varstore: UInt8 = 0x01

    static func effect(_ effect: Effect, led: LED) -> Report {
        let head = [varstore, led.rawValue]
        let tail: [UInt8] = switch effect {
        case .off: [0x00, 0, 0, 0]
        case .solid(let c): [0x01, 0, 0, 1] + c.bytes
        case .spectrum: [0x03, 0, 0, 0]
        case .breatheRandom: [0x02, 0, 0, 0]
        case .breathe(let c): [0x02, 1, 0, 1] + c.bytes
        case .breatheDual(let a, let b): [0x02, 2, 0, 2] + a.bytes + b.bytes
        case .reactive(let speed, let c): [0x05, 0, min(max(speed, 1), 4), 1] + c.bytes
        }
        let args = head + tail
        return Report(tid: 0x3F, cls: 0x0F, cmd: 0x02, size: UInt8(args.count), args: args)
    }

    static func getBrightness(led: LED) -> Report {
        Report(tid: 0x3F, cls: 0x0F, cmd: 0x84, size: 3, args: [varstore, led.rawValue])
    }

    /// percent 0...100
    static func setBrightness(_ percent: Int, led: LED) -> Report {
        let raw = UInt8((min(max(percent, 0), 100) * 255 + 50) / 100)
        return Report(tid: 0x3F, cls: 0x0F, cmd: 0x04, size: 3, args: [varstore, led.rawValue, raw])
    }

    static let getPollRate = Report(tid: 0x3F, cls: 0x00, cmd: 0x85, size: 1)

    static func setPollRate(_ rate: PollRate) -> Report {
        Report(tid: 0x3F, cls: 0x00, cmd: 0x05, size: 1, args: [rate.code])
    }

    static let getDPI = Report(tid: 0xFF, cls: 0x04, cmd: 0x85, size: 7, args: [varstore])

    static func setDPI(_ dpi: Int) -> Report {
        let v = UInt16(min(max(dpi, 100), 16000))
        let hi = UInt8(v >> 8), lo = UInt8(v & 0xFF)
        return Report(tid: 0xFF, cls: 0x04, cmd: 0x05, size: 7, args: [varstore, hi, lo, hi, lo, 0, 0])
    }
}
