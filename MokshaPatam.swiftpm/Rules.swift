import SwiftUI

// rules
let ladders = [10: 23, 17: 69, 20: 32, 22: 60, 27: 41, 28: 50, 37: 66, 45: 67, 46: 62, 54: 68]
let snakes = [12: 8, 16: 4, 24: 7, 29: 6, 44: 9, 52: 35, 55: 3, 61: 13, 63: 2, 72: 51]
let feet = ladders.keys.sorted()
let heads = snakes.keys.sorted()
let moksha = 68
let names = [
    "birth", "illusion", "anger", "greed", "earth plane", "delusion", "vanity", "avarice", "desire",
    "purification", "gandharvas", "envy", "emptiness", "astral plane", "fantasy", "jealousy", "compassion", "joy",
    "karma", "charity", "atonement", "dharma", "heaven", "bad company", "good company", "sorrow", "selfless service",
    "true dharma", "adharma", "good tendencies", "holiness", "balance", "fragrance", "taste", "purgatory", "clarity",
    "wisdom", "prana", "apana", "vyana", "human plane", "agni", "human birth", "ignorance", "knowledge",
    "discernment", "saraswati", "yamuna", "ganga", "austerity", "earth", "violence", "water", "devotion",
    "ego", "om", "air", "fire", "truth", "good intellect", "bad intellect", "happiness", "darkness",
    "nature", "inner space", "bliss", "cosmic good", "moksha!", "brahma", "sattva", "rajas", "tamas",
]

func name(_ square: Int) -> String {
    names[square - 1]
}

func colors(ofSnake head: Int) -> (skin: Hex, stripe: Hex) {
    snakeColors[heads.firstIndex(of: head)! % snakeColors.count]
}

// layout
let page = CGSize(width: 800, height: 580)
let tileSize = 68.0
let boardX = 20.0
let boardY = 16.0
let boardBox = CGRect(x: boardX, y: boardY, width: tileSize * 9, height: tileSize * 8)
let matX = 718.0
let matY = 285.0
let matBox = CGRect(x: matX - 72, y: matY - 150, width: 144, height: 300)

func at(_ square: Int) -> CGPoint {
    let row = (square - 1) / 9
    let step = (square - 1) % 9
    let column = row % 2 == 0 ? step : 8 - step
    return CGPoint(x: boardX + (Double(column) + 0.5) * tileSize, y: boardY + (Double(7 - row) + 0.5) * tileSize)
}

func square(at point: CGPoint) -> Int? {
    let column = Int(floor((point.x - boardX) / tileSize))
    let row = 7 - Int(floor((point.y - boardY) / tileSize))
    guard 0...8 ~= column, 0...7 ~= row else { return nil }
    return row * 9 + (row % 2 == 0 ? column : 8 - column) + 1
}

func isDark(_ square: Int) -> Bool {
    let row = (square - 1) / 9
    let column = Int((at(square).x - boardX) / tileSize)
    return (row + column) % 2 == 1
}

func tileColor(_ square: Int) -> Hex {
    if square == moksha { return orange }
    let color = rowColors[(square - 1) / 9]
    return isDark(square) ? color : tint(color)
}

// pieces
enum Mood {
    case ok, scared, happy
}

struct Pin {
    var x = 0.0
    var y = 0.0
    var wide = 1.0
    var tall = 1.0
    var lift = 0.0
    var turn = 0.0
}

struct Cowrie {
    var up: Bool
    var x: Double
    var y: Double
    var turn: Double
    var flip = 1.0
    var size = 1.0
    var lift = 0.0
    var lit = false
}

struct Bubble {
    var text: String
    var at: CGPoint
    var size = 0.75
    var opacity = 0.0
}

struct Puff {
    var x: Double
    var y: Double
    var angle: Double
    var r: Double
    var color: Hex
    var t = 0.0
}

struct Tile: Equatable {
    var wide = 1.0
    var tall = 1.0
    var drop = 0.0
    var opacity = 1.0
}

struct Snake {
    var awake = 0.0
    var peek = 0.0
    var lunge = 0.0
    var reach = 36.0
    var chomp = 0.0
    var bulge = -1.0
    var wakeups = 0
}
