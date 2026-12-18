import Foundation
import simd

// arkit needs sharp corners to find a table, and plain desks don't have any.
// but it always knows how the ipad moved. so take two pictures from different spots and try lots of heights:
// at the right one, the desk in the first picture lands exactly on the desk in the second
struct Shot: Sendable {
    static let wide = 160, tall = 120
    var pixels: [Float] // brightness, small
    let pose: simd_float4x4, focal: SIMD2<Float>, middle: SIMD2<Float> // the lens, in small pixels
    var spot: SIMD3<Float> { SIMD3(pose.columns.3.x, pose.columns.3.y, pose.columns.3.z) }
    var turn: simd_float3x3 { simd_float3x3(SIMD3(pose.columns.0.x, pose.columns.0.y, pose.columns.0.z), SIMD3(pose.columns.1.x, pose.columns.1.y, pose.columns.1.z), SIMD3(pose.columns.2.x, pose.columns.2.y, pose.columns.2.z)) }

    // take away the soft shading and keep the little details
    func detailed() -> Shot {
        let w = Shot.wide, h = Shot.tall
        var sums = [Float](repeating: 0, count: (w + 1) * (h + 1)), out = self
        for y in 0..<h {
            var row: Float = 0
            for x in 0..<w {
                row += pixels[y * w + x]
                sums[(y + 1) * (w + 1) + x + 1] = sums[y * (w + 1) + x + 1] + row
            }
        }
        for y in 0..<h {
            for x in 0..<w {
                let l = max(0, x - 4), r = min(w, x + 5), t = max(0, y - 4), b = min(h, y + 5)
                let around = sums[b * (w + 1) + r] - sums[t * (w + 1) + r] - sums[b * (w + 1) + l] + sums[t * (w + 1) + l]
                out.pixels[y * w + x] = pixels[y * w + x] - around / Float((r - l) * (b - t))
            }
        }
        return out
    }
}

actor DeskFinder {
    private let lowest: Float = -1.6, step: Float = 0.01, count = 170 // heights to try, from where the ipad started
    private var shots: [Shot] = [], same: [Float], most: [Float] // how well each height matched, and the best it could have been
    private(set) var match: Float = 0

    init() {
        same = [Float](repeating: 0, count: count)
        most = same
    }

    // gives back the height once it's sure
    func look(_ raw: Shot) -> Float? {
        let new = raw.detailed()
        let others = shots.filter { 0.05...0.4 ~= distance($0.spot, new.spot) }
        if !others.isEmpty {
            for i in 0..<count { same[i] *= 0.93; most[i] *= 0.93 }
            for old in Set([0, others.count / 2, others.count - 1]).map({ others[$0] }) { compare(new, old) }
        }
        if shots.allSatisfy({ distance($0.spot, new.spot) > 0.03 }) { shots = shots.suffix(11) + [new] }
        return answer()
    }

    private func compare(_ new: Shot, _ old: Shot) {
        let w = Shot.wide, h = Shot.tall, back = old.turn.transpose, from = back * (new.spot - old.spot), turn = back * new.turn
        var rays: [(way: SIMD3<Float>, value: Float)] = []
        for y in stride(from: h / 5, to: h * 4 / 5, by: 3) { // the middle of the picture
            for x in stride(from: w / 5, to: w * 4 / 5, by: 3) {
                let ray = SIMD3((Float(x) - new.middle.x) / new.focal.x, -(Float(y) - new.middle.y) / new.focal.y, -1), down = (new.turn * ray).y
                if down < -0.15 { rays.append((turn * ray / down, new.pixels[y * w + x])) }
            }
        }
        if rays.count < 250 { return }
        old.pixels.withUnsafeBufferPointer { picture in
            for i in 0..<count {
                let drop = lowest + Float(i) * step - new.spot.y
                if drop > -0.12 || lowest + Float(i) * step > old.spot.y - 0.12 { continue }
                var ab: Float = 0, aa: Float = 0, bb: Float = 0, seen = 0
                for ray in rays {
                    let p = from + ray.way * drop
                    if p.z > -0.05 { continue }
                    let x = old.middle.x - p.x / p.z * old.focal.x, y = old.middle.y + p.y / p.z * old.focal.y
                    if x < 1 || y < 1 || x >= Float(w - 2) || y >= Float(h - 2) { continue }
                    let k = Int(y) * w + Int(x), fx = x - Float(Int(x)), fy = y - Float(Int(y))
                    let top = picture[k] + (picture[k + 1] - picture[k]) * fx, low = picture[k + w] + (picture[k + w + 1] - picture[k + w]) * fx
                    let b = top + (low - top) * fy
                    ab += ray.value * b; aa += ray.value * ray.value; bb += b * b; seen += 1
                }
                if seen * 2 < rays.count { continue }
                same[i] += ab / Float(seen)
                most[i] += (aa * bb).squareRoot() / Float(seen) + 0.02 // so camera noise doesn't count
            }
        }
    }

    private func answer() -> Float? {
        let enough = (most.max() ?? 0) * 0.3
        let score = (0..<count).map { most[$0] > enough && most[$0] > 0 ? same[$0] / most[$0] : 0 }
        guard var best = score.indices.max(by: { score[$0] < score[$1] }) else { return nil }
        // a table is higher than the floor, so if two heights both fit go with the top one
        for i in score.indices where i > best + 12 && score[i] > score[best] * 0.8 && score[i] > score[max(0, i - 1)] && score[i] >= score[min(count - 1, i + 1)] { best = i }
        match = score[best]
        let rest = score.indices.filter { abs($0 - best) > 6 }.map { score[$0] }.sorted(), usual = rest[rest.count * 3 / 4]
        if match < 0.35 || match < usual + 0.2 { return nil }
        // the real top is somewhere between the steps
        if best == 0 || best == count - 1 { return nil }
        let l = score[best - 1], m = score[best], r = score[best + 1], bend = l - 2 * m + r
        return lowest + step * (Float(best) + (bend < 0 ? max(-0.5, min(0.5, 0.5 * (l - r) / bend)) : 0))
    }
}
