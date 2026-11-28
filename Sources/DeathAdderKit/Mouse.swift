import CRazerUSB

public enum MouseError: Error {
    case io(Int32)
    case status(UInt8)
}

/// Razer DeathAdder Elite (USB 1532:005C).
public final class Mouse {
    public static let vendorID: UInt16 = 0x1532
    public static let productID: UInt16 = 0x005C
    public static let dpiRange = 100...16000

    private let dev: OpaquePointer

    public static func open() -> Mouse? {
        razer_open(vendorID, productID).map(Mouse.init)
    }

    private init(_ dev: OpaquePointer) { self.dev = dev }
    deinit { razer_close(dev) }

    @discardableResult
    func send(_ report: Report) throws -> Report {
        var resp = [UInt8](repeating: 0, count: Report.length)
        let r = razer_transfer(dev, report.bytes, &resp)
        guard r == 0 else { throw MouseError.io(r) }
        let reply = Report(bytes: resp)
        guard reply.status == 0x02 else { throw MouseError.status(reply.status) }
        return reply
    }

    public func dpi() throws -> Int {
        let a = try send(.getDPI).args
        return Int(a[a.startIndex + 1]) << 8 | Int(a[a.startIndex + 2])
    }

    public func setDPI(_ dpi: Int) throws { try send(.setDPI(dpi)) }

    public func pollRate() throws -> PollRate? {
        PollRate(code: try send(.getPollRate).args.first ?? 0)
    }

    public func setPollRate(_ rate: PollRate) throws { try send(.setPollRate(rate)) }

    /// 0...100
    public func brightness(_ led: LED) throws -> Int {
        let a = try send(.getBrightness(led: led)).args
        return (Int(a[a.startIndex + 2]) * 100 + 127) / 255
    }

    public func setBrightness(_ percent: Int, led: LED) throws { try send(.setBrightness(percent, led: led)) }

    public func setEffect(_ effect: Effect, led: LED) throws { try send(.effect(effect, led: led)) }
}

/// Reports attach/detach of the mouse on the main run loop. Keep the instance alive.
public final class MouseWatcher {
    private let handler: (Bool) -> Void

    public init(_ handler: @escaping (_ attached: Bool) -> Void) {
        self.handler = handler
        let ctx = Unmanaged.passRetained(self).toOpaque()
        razer_watch(Mouse.vendorID, Mouse.productID, { ctx, attached in
            Unmanaged<MouseWatcher>.fromOpaque(ctx!).takeUnretainedValue().handler(attached != 0)
        }, ctx)
    }
}
