import SwiftUI

typealias Hex = UInt32

// colors
let ink: Hex = 0x2E211B
let cream: Hex = 0xEAE0C7
let paper: Hex = 0xF5F0E3
let orange: Hex = 0xC06225
let faded: Hex = 0xB0A282

let rowColors: [Hex] = [0xC77B60, 0xD99A62, 0xE4BC6C, 0xB3B57E, 0x86ADA2, 0x86A5BF, 0xA49BC4, 0xD0A3B5]
let rowInks: [Hex] = [0x8E4530, 0x9C5A22, 0x94690F, 0x66692F, 0x3B6B5F, 0x3F6384, 0x5E5490, 0x8D5670]
let snakeColors: [(skin: Hex, stripe: Hex)] = [
    (0xB23F2C, 0xF2C79B),
    (0x2F4B6E, 0xEDBE55),
    (0x5F3B6C, 0xEBA08F),
    (0x1F5F66, 0xF1DDAA),
    (0x8C2F4D, 0xF4BCA9),
]

extension Color {
    init(_ hex: Hex) {
        let red = Double(hex >> 16 & 255)
        let green = Double(hex >> 8 & 255)
        let blue = Double(hex & 255)
        self.init(.sRGB, red: red / 255, green: green / 255, blue: blue / 255)
    }
}

func blend(_ color: Hex, with other: Hex, _ amount: Double) -> Hex {
    var result: Hex = 0
    for shift: Hex in [16, 8, 0] {
        let a = Double(color >> shift & 255)
        let b = Double(other >> shift & 255)
        result |= Hex(mix(a, b, amount).rounded()) << shift
    }
    return result
}

func tint(_ color: Hex) -> Hex {
    blend(color, with: 0xFAF4E6, 0.58)
}

// maths
func mix(_ a: Double, _ b: Double, _ t: Double) -> Double {
    a + (b - a) * t
}

func mix(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
    CGPoint(x: mix(a.x, b.x, t), y: mix(a.y, b.y, t))
}

func clamp(_ x: Double) -> Double {
    min(1, max(0, x))
}

func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
    hypot(b.x - a.x, b.y - a.y)
}

// easing
func smooth(_ t: Double) -> Double {
    t * t * (3 - 2 * t)
}

func easeOut(_ t: Double) -> Double {
    1 - pow(1 - t, 3)
}

func easeInOut(_ t: Double) -> Double {
    t < 0.5 ? 2 * t * t : 1 - pow(-2 * t + 2, 2) / 2
}

func overshoot(_ t: Double, by amount: Double) -> Double {
    let s = t - 1
    return 1 + (amount + 1) * pow(s, 3) + amount * pow(s, 2)
}

func wave(_ time: Double, _ length: Double) -> Double {
    (1 - cos(2 * .pi * time / length)) / 2
}

func noise(_ seed: Double) -> Double {
    let x = sin(seed * 127.1 + 3.7) * 43758.5
    return x - floor(x)
}

// shapes
enum Lotus {
    static let leafL = "M-2 19C-9 10 -21 11 -26 18C-17 24 -8 23 -2 19Z"
    static let leafR = "M2 19C9 10 21 11 26 18C17 24 8 23 2 19Z"
    static let middle = "M0 -33C10 -23 13 -6 10 6C7 14 3 17 0 17C-3 17 -7 14 -10 6C-13 -6 -10 -23 0 -33Z"
    static let left = "M0 17C-12 16 -20 6 -19 -10C-10 -7 -3 2 0 17Z"
    static let right = "M0 17C12 16 20 6 19 -10C10 -7 3 2 0 17Z"
    static let shine = "M0 -27C4 -19 6 -8 5 2"
    static let petal = "M0 6C-9 -4 -8 -22 0 -30C8 -22 9 -4 0 6Z"
    static let angles = [-80.0, -48, -16, 16, 48, 80]
}

enum Shell {
    static let outline = "M0 -31C10 -31 22 -17 21 2C20 18 10 31 1 31C-9 31 -21 19 -21 1C-21 -17 -10 -31 0 -31Z"
    static let shade = "M-15 -14C-19 0 -15 17 -6 25C-11 12 -12 -4 -8 -22C-11 -21 -13 -18 -15 -14Z"
    static let mouth = "M-1 -25C7 -14 9 10 2 25C-7 12 -9 -12 -1 -25Z"
    static let back = "M0 -22C8 -22 14 -11 14 2C14 13 7 22 1 22C-7 22 -14 13 -14 1C-14 -11 -7 -22 0 -22Z"
    static let shine = "M-16 -9C-14 -17 -10 -22 -6 -25"
    static let spots = [(-5.0, -9.0, 3.0), (5, -3, 2.4), (-4, 4, 2.2), (4, 11, 2.8), (4, -14, 1.8), (-5, 14, 1.7)]
    static let teeth: Path = {
        var path = Path()
        for i in 0..<9 {
            let y = -18 + Double(i) * 4.5
            let gap = 6.5 * sin(Double(i + 1) / 10 * .pi) + 2
            let lean = y * 0.08
            path.line(-gap - 2.5 + lean, y, -gap + 2 + lean, y)
            path.line(gap + 2.5 + lean, y, gap - 2 + lean, y)
        }
        return path
    }()
}

let snakeHead = "M-9 -9C0 -14 16 -11 17 0C16 11 0 14 -9 9Z"
let appleLogo = "M788.1 340.9c-5.8 4.5-108.2 62.2-108.2 190.5 0 148.4 130.3 200.9 134.2 202.2-.6 3.2-20.7 71.9-68.7 141.9-42.8 61.6-87.5 123.1-155.5 123.1s-85.5-39.5-164-39.5c-76.5 0-103.7 40.8-165.9 40.8s-105.6-57-155.5-127C46.7 790.7 0 663 0 541.8c0-194.4 126.4-297.5 250.8-297.5 66.1 0 121.2 43.4 162.7 43.4 39.5 0 101.1-46 176.3-46 28.5 0 130.9 2.6 198.3 99.2zm-234-181.5c31.1-36.9 53.1-88.1 53.1-139.3 0-7.1-.6-14.3-1.9-20.1-50.6 1.9-110.8 33.7-147.1 75.8-28.5 32.4-55.1 83.6-55.1 135.5 0 7.8 1.3 15.6 1.9 18.1 3.2.6 8.4 1.3 13.6 1.3 45.4 0 102.5-30.4 135.5-71.3z"
let nextArrow = "M4.66215 0C-1.44709 0.403369 -0.266408 5.88222 1.08759 8.57122C3.74143 11.5964 9.79652 18.2853 12.7861 20.8399C15.7758 23.3945 18.7979 21.9043 19.9353 20.8399C22.4266 17.9828 28.0593 11.5292 30.6589 8.57122C34.0385 1.84864 29.9007 0.0560002 27.4093 0C19.2853 1.84868 11.1614 1.84868 4.66215 0Z"
