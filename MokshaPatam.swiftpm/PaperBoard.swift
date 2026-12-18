import RealityKit
import SwiftUI

@MainActor final class PaperBoard {
    let root = Entity()
    private let size: Float = 0.0006
    private let game: Game
    private let roller = Roller()

    private var tiles: [Entity] = []
    private var ladderPapers: [PaperLadder] = []
    private var snakePapers: [PaperSnake] = []
    private var shells: [PaperShell] = []
    private let lotus = PaperLotus()
    private let bubble = PaperBubble()
    private let tip = PaperBubble()
    private let mat = paperMat().withoutShadow()
    private let ladderGroup = Entity()
    private let snakeGroup = Entity()
    private let shellGroup = Entity()

    private var shownTiles = [Tile?](repeating: nil, count: 72)
    private var puffs: [Int: Entity] = [:]
    private var puffPapers: [String: Entity] = [:]

    init(_ game: Game) {
        self.game = game
        root.scale = SIMD3(repeating: size)
        let pieces = [paperSheets().withoutShadow(), mat, ladderGroup, snakeGroup, shellGroup, roller.root, lotus.root, bubble.root, tip.root]
        for piece in pieces { root.addChild(piece) }
    }

    // building
    func build() async {
        let print = Print(game.printSquares(4), CGRect(origin: .zero, size: page))
        for square in 1...72 {
            let tile = paperTile(square, print).withoutShadow()
            tile.fade(to: 0)
            tiles.append(tile)
            root.addChild(tile)
            await rest()
        }
        for foot in feet {
            let ladder = PaperLadder(foot)
            ladderPapers.append(ladder)
            ladderGroup.addChild(ladder.root)
            await rest()
        }
        for head in heads {
            let snake = PaperSnake(head)
            snakePapers.append(snake)
            snakeGroup.addChild(snake.root)
            await rest()
        }
        for _ in 0..<6 {
            let shell = PaperShell()
            shells.append(shell)
            shellGroup.addChild(shell.root)
            await rest()
        }
        game.roll = { [roller] old, new in await roller.roll(old, new) }
    }

    private func rest() async {
        try? await Task.sleep(for: .milliseconds(4))
    }

    // updating
    func update(_ time: Double, facing: simd_quatf) {
        let height = pretend ? 0 : -Float(squareHeight)
        root.position = SIMD3(Float(game.shake.x), height, Float(game.shake.y)) * size

        updateTiles()
        ladderGroup.fade(to: game.ladderOpacity)
        snakeGroup.fade(to: game.snakeOpacity)
        shellGroup.fade(to: game.cowrieOpacity)
        mat.fade(to: game.matOpacity)
        mat.scale = SIMD3(repeating: Float(game.matSize))

        for ladder in ladderPapers { ladder.update(game) }
        for snake in snakePapers { snake.update(game, time, facing: facing) }
        for (i, shell) in shells.enumerated() {
            if roller.rolling {
                shell.root.transform = roller.position(of: i)
            } else {
                shell.update(game.cowries[i])
            }
        }
        lotus.update(game, time)
        updateBubbles(facing)
        updatePuffs()
    }

    private func updateTiles() {
        for (i, paper) in tiles.enumerated() {
            let tile = game.tiles[i]
            if shownTiles[i] == tile { continue }
            shownTiles[i] = tile
            let lift = tile.opacity < 1 ? tile.drop * 4 : -tile.drop
            paper.position = spot(at(i + 1), squareHeight + lift)
            paper.fade(to: tile.opacity)
        }
    }

    private func updateBubbles(_ facing: simd_quatf) {
        if let said = game.bubble {
            let position = spot(said.at.x, said.at.y - 26, boardTop + 12)
            bubble.show(said.text, position, size: said.size, opacity: said.opacity, facing: facing)
        } else {
            bubble.root.isEnabled = false
        }
        if let square = game.tip {
            tip.show("\(square) · \(name(square))", spot(at(square), boardTop + 14), size: 0.8, opacity: game.tipOpacity, facing: facing)
        }
    }

    private func updatePuffs() {
        for (id, paper) in puffs where game.puffs[id] == nil {
            paper.removeFromParent()
            puffs[id] = nil
        }
        for (id, puff) in game.puffs {
            let paper = puffs[id] ?? addPuff(id, puff)
            let t = easeOut(puff.t)
            let x = puff.x + cos(puff.angle) * 30 * t
            let y = puff.y - 18 + sin(puff.angle) * 30 * t
            paper.position = spot(x, y, boardTop + 3 + 12 * sin(puff.t * .pi))
            paper.scale = SIMD3(repeating: Float(mix(1, 0.3, t)))
            paper.fade(to: 1 - t)
        }
    }

    private func addPuff(_ id: Int, _ puff: Puff) -> Entity {
        let kind = "\(puff.r) \(puff.color)"
        let original = puffPapers[kind] ?? cut(Path(dot: puff.r), puff.color)
        puffPapers[kind] = original
        let paper = original.clone(recursive: true)
        puffs[id] = paper
        root.addChild(paper)
        return paper
    }
}
