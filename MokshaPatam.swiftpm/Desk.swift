import Foundation
import simd

// photo
struct Photo: Sendable {
    static let width = 160
    static let height = 120

    var pixels: [Float]
    let time: Double
    let camera: simd_float4x4
    let focal: SIMD2<Float>
    let center: SIMD2<Float>

    var position: SIMD3<Float> {
        SIMD3(camera.columns.3.x, camera.columns.3.y, camera.columns.3.z)
    }

    var rotation: simd_float3x3 {
        let (x, y, z, _) = camera.columns
        return simd_float3x3(SIMD3(x.x, x.y, x.z), SIMD3(y.x, y.y, y.z), SIMD3(z.x, z.y, z.z))
    }

    func withoutShading() -> Photo {
        let sums = runningSums()
        let row = Photo.width + 1
        var copy = self
        for y in 0..<Photo.height {
            let top = max(0, y - 4)
            let bottom = min(Photo.height, y + 5)
            for x in 0..<Photo.width {
                let left = max(0, x - 4)
                let right = min(Photo.width, x + 5)
                let total = sums[bottom * row + right] - sums[top * row + right] - sums[bottom * row + left] + sums[top * row + left]
                let average = total / Float((right - left) * (bottom - top))
                copy.pixels[y * Photo.width + x] -= average
            }
        }
        return copy
    }

    private func runningSums() -> [Float] {
        let row = Photo.width + 1
        var sums = [Float](repeating: 0, count: row * (Photo.height + 1))
        for y in 0..<Photo.height {
            var line: Float = 0
            for x in 0..<Photo.width {
                line += pixels[y * Photo.width + x]
                sums[(y + 1) * row + x + 1] = sums[y * row + x + 1] + line
            }
        }
        return sums
    }
}

actor DeskFinder {
    private static let lowest: Float = -1.6
    private static let step: Float = 0.01
    private static let count = 170

    private let warmUp = 4.0
    private let memory = 3.0

    private var firstTime: Double?
    private var photos: [Photo] = []
    private var answers: [Float] = []
    private var matched = [Float](repeating: 0, count: count)
    private var possible = [Float](repeating: 0, count: count)

    func look(at photo: Photo) -> Float? {
        let start = firstTime ?? photo.time
        firstTime = start
        if photo.time - start < warmUp { return nil }

        let new = photo.withoutShading()
        photos.removeAll { new.time - $0.time > memory }
        let useful = photos.filter { 0.05...0.4 ~= distance($0.position, new.position) }
        if !useful.isEmpty {
            forget()
            for i in Set([0, useful.count / 2, useful.count - 1]) {
                compare(new, with: useful[i])
            }
            if let height = bestHeight() { answers = answers.suffix(7) + [height] }
        }
        if photos.allSatisfy({ distance($0.position, new.position) > 0.03 }) {
            photos.append(new)
        }
        return agreedHeight()
    }

    private func agreedHeight() -> Float? {
        let sorted = answers.sorted()
        if sorted.count < 8 || sorted.last! - sorted.first! > 0.015 { return nil }
        return sorted[4]
    }

    private func height(_ i: Int) -> Float {
        DeskFinder.lowest + Float(i) * DeskFinder.step
    }

    private func forget() {
        for i in 0..<DeskFinder.count {
            matched[i] *= 0.8
            possible[i] *= 0.8
        }
    }

    // comparing
    private struct Ray {
        let direction: SIMD3<Float>
        let brightness: Float
    }

    private func compare(_ new: Photo, with old: Photo) {
        let rays = raysTowardsDesk(from: new, seenBy: old)
        if rays.count < 250 { return }
        let start = old.rotation.transpose * (new.position - old.position)

        for i in 0..<DeskFinder.count {
            let down = height(i) - new.position.y
            if down > -0.12 || height(i) > old.position.y - 0.12 { continue }

            var both: Float = 0
            var newTotal: Float = 0
            var oldTotal: Float = 0
            var seen: Float = 0
            for ray in rays {
                guard let brightness = old.brightness(at: start + ray.direction * down) else { continue }
                both += ray.brightness * brightness
                newTotal += ray.brightness * ray.brightness
                oldTotal += brightness * brightness
                seen += 1
            }
            if seen * 2 < Float(rays.count) { continue }
            matched[i] += both / seen
            possible[i] += (newTotal * oldTotal).squareRoot() / seen + 0.02
        }
    }

    private func raysTowardsDesk(from new: Photo, seenBy old: Photo) -> [Ray] {
        let turn = old.rotation.transpose * new.rotation
        let width = Photo.width
        let height = Photo.height
        var rays: [Ray] = []
        for y in stride(from: height / 5, to: height * 4 / 5, by: 3) {
            for x in stride(from: width / 5, to: width * 4 / 5, by: 3) {
                let ray = SIMD3((Float(x) - new.center.x) / new.focal.x, (new.center.y - Float(y)) / new.focal.y, -1)
                let down = (new.rotation * ray).y
                if down < -0.15 {
                    rays.append(Ray(direction: turn * ray / down, brightness: new.pixels[y * width + x]))
                }
            }
        }
        return rays
    }

    // answering
    private func bestHeight() -> Float? {
        let enough = max(0.0001, possible.max()! * 0.3)
        let scores = (0..<DeskFinder.count).map { possible[$0] > enough ? matched[$0] / possible[$0] : 0 }
        let best = highestPeak(in: scores)
        if best == 0 || best == scores.count - 1 { return nil }
        let score = scores[best]

        let others = scores.indices.filter { abs($0 - best) > 6 }.map { scores[$0] }.sorted()
        let usual = others[others.count * 3 / 4]
        if score < 0.35 || score < usual + 0.2 { return nil }

        let before = scores[best - 1]
        let after = scores[best + 1]
        let bend = before - 2 * score + after
        let nudge = bend < 0 ? 0.5 * (before - after) / bend : 0
        return height(best) + DeskFinder.step * min(0.5, max(-0.5, nudge))
    }

    private func highestPeak(in scores: [Float]) -> Int {
        var best = scores.indices.max { scores[$0] < scores[$1] }!
        for i in scores.indices.dropFirst().dropLast() where i > best + 12 {
            let isPeak = scores[i] > scores[i - 1] && scores[i] >= scores[i + 1]
            if isPeak, scores[i] > scores[best] * 0.8 { best = i }
        }
        return best
    }
}

extension Photo {
    func brightness(at point: SIMD3<Float>) -> Float? {
        if point.z > -0.05 { return nil }
        let x = center.x - point.x / point.z * focal.x
        let y = center.y + point.y / point.z * focal.y
        if x < 1 || y < 1 || x >= Float(Photo.width - 2) || y >= Float(Photo.height - 2) { return nil }

        let i = Int(y) * Photo.width + Int(x)
        let across = x - x.rounded(.down)
        let down = y - y.rounded(.down)
        let top = pixels[i] + (pixels[i + 1] - pixels[i]) * across
        let below = i + Photo.width
        let bottom = pixels[below] + (pixels[below + 1] - pixels[below]) * across
        return top + (bottom - top) * down
    }
}
