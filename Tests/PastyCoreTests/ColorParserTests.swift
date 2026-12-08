import Testing
@testable import PastyCore

@Suite struct ColorParserTests {
    @Test(arguments: ["#fff", "#FFFFFF", "#ffffff80", "rgb(255, 255, 255)", "rgba(255,255,255,0.5)", "hsl(0, 0%, 100%)"])
    func parses(_ s: String) {
        #expect(ColorParser.hex(from: s) != nil)
    }

    @Test func rgbToHex() {
        #expect(ColorParser.hex(from: "rgb(79,124,255)") == "#4F7CFF")
    }

    @Test func shortHexExpands() {
        #expect(ColorParser.hex(from: "#0af") == "#00AAFF")
    }

    @Test func hslToHex() {
        #expect(ColorParser.hex(from: "hsl(0, 100%, 50%)") == "#FF0000")
    }

    @Test func notAColor() {
        #expect(ColorParser.hex(from: "#zzz") == nil)
        #expect(ColorParser.hex(from: "fff") == nil)
        #expect(ColorParser.hex(from: "rgb(300, 0, 0)") == nil)
        #expect(ColorParser.hex(from: "цвет #fff") == nil)
    }
}
