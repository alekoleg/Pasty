import Foundation

/// Распознаёт цвет в строке: #RGB, #RRGGBB, #RRGGBBAA, rgb(), rgba(), hsl(), hsla().
public enum ColorParser {
    public static func hex(from text: String) -> String? {
        let s = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !s.isEmpty, s.count <= 64 else { return nil }
        if s.hasPrefix("#") { return parseHex(String(s.dropFirst())) }
        if let args = functionArgs(s, names: ["rgb", "rgba"]) { return parseRGB(args) }
        if let args = functionArgs(s, names: ["hsl", "hsla"]) { return parseHSL(args) }
        return nil
    }

    private static func parseHex(_ h: String) -> String? {
        guard h.allSatisfy(\.isHexDigit) else { return nil }
        switch h.count {
        case 3: return "#" + h.map { "\($0)\($0)" }.joined().uppercased()
        case 6, 8: return "#" + h.uppercased()
        default: return nil
        }
    }

    private static func functionArgs(_ s: String, names: [String]) -> [String]? {
        for name in names where s.hasPrefix(name + "(") && s.hasSuffix(")") {
            let inner = s.dropFirst(name.count + 1).dropLast()
            let parts = inner.split(whereSeparator: { $0 == "," || $0 == " " || $0 == "/" })
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            return parts
        }
        return nil
    }

    private static func parseRGB(_ a: [String]) -> String? {
        guard a.count == 3 || a.count == 4 else { return nil }
        let rgb = a.prefix(3).compactMap { Int($0) }
        guard rgb.count == 3, rgb.allSatisfy({ (0...255).contains($0) }) else { return nil }
        var hex = "#" + rgb.map { String(format: "%02X", $0) }.joined()
        if a.count == 4 {
            guard let alpha = parseAlpha(a[3]) else { return nil }
            if alpha < 255 { hex += String(format: "%02X", alpha) }
        }
        return hex
    }

    private static func parseHSL(_ a: [String]) -> String? {
        guard a.count == 3 || a.count == 4,
              let h = Double(a[0].replacingOccurrences(of: "deg", with: "")),
              let s = percent(a[1]), let l = percent(a[2]) else { return nil }
        let c = (1 - abs(2 * l - 1)) * s
        let hh = (h.truncatingRemainder(dividingBy: 360) + 360).truncatingRemainder(dividingBy: 360) / 60
        let x = c * (1 - abs(hh.truncatingRemainder(dividingBy: 2) - 1))
        let (r1, g1, b1): (Double, Double, Double) = switch hh {
        case 0..<1: (c, x, 0)
        case 1..<2: (x, c, 0)
        case 2..<3: (0, c, x)
        case 3..<4: (0, x, c)
        case 4..<5: (x, 0, c)
        default: (c, 0, x)
        }
        let m = l - c / 2
        let comps = [r1, g1, b1].map { Int((($0 + m) * 255).rounded()) }
        var hex = "#" + comps.map { String(format: "%02X", min(255, max(0, $0))) }.joined()
        if a.count == 4 {
            guard let alpha = parseAlpha(a[3]) else { return nil }
            if alpha < 255 { hex += String(format: "%02X", alpha) }
        }
        return hex
    }

    private static func percent(_ s: String) -> Double? {
        guard s.hasSuffix("%"), let v = Double(s.dropLast()), (0...100).contains(v) else { return nil }
        return v / 100
    }

    private static func parseAlpha(_ s: String) -> Int? {
        if s.hasSuffix("%") { return percent(s).map { Int(($0 * 255).rounded()) } }
        guard let v = Double(s), (0...1).contains(v) else { return nil }
        return Int((v * 255).rounded())
    }
}
