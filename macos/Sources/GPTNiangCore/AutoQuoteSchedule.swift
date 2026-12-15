import Foundation

/// Count a full quiet interval after visibility, interaction, or sleep changes.
/// Uses monotonic seconds; never catches up by showing several missed quotes.
public struct AutoQuoteSchedule {
    public static let intervals = [60, 300, 900]
    private var lastTick: Double?
    private var nextQuote: Double?
    private var previousEnabled = false
    private var previousInterval = 300.0

    public init() {}

    public static func parse(_ text: String, multiplier: Int) -> Double? {
        let raw = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard [1, 60, 3600].contains(multiplier),
              raw.range(of: #"^[0-9]+(?:\.[0-9]+)?$"#, options: .regularExpression) != nil,
              let number = Double(raw) else { return nil }
        let seconds = (number * Double(multiplier) * 1000).rounded() / 1000
        return (10...86400).contains(seconds) ? seconds : nil
    }

    public static func validInterval(_ value: Double) -> Double {
        value.isFinite && (10...86400).contains(value) ? value : 300
    }

    public mutating func poll(now: Double, enabled: Bool, interval: Double, eligible: Bool) -> Bool {
        let interval = Self.validInterval(interval)
        let gap = lastTick.map { now - $0 }
        let reset = enabled != previousEnabled || interval != previousInterval ||
            gap == nil || gap! < 0 || gap! > 5
        previousEnabled = enabled
        previousInterval = interval
        lastTick = now
        guard enabled, eligible, now.isFinite else { nextQuote = nil; return false }
        if reset || nextQuote == nil { nextQuote = now + Double(interval); return false }
        guard now >= nextQuote! else { return false }
        nextQuote = now + Double(interval)
        return true
    }
}
