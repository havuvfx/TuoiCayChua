import Foundation
import Vision
import UIKit
import CoreGraphics

/// Ước lượng số cây và gợi ý chia khu vực theo diện tích từ 1 ảnh.
/// LƯU Ý: đây là heuristic dấ trên Vision saliency, không phải nhận diện "cây" thật sự.
enum PlantEstimator {

    static func estimatePlantCount(in image: UIImage, polygon: [CGPoint], completion: @escaping (Int) -> Void) {
        guard let cgImage = image.cgImage, polygon.count >= 3 else {
            completion(0)
            return
        }

        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
                guard let observation = request.results?.first,
                      let mask = try? observation.pixelBuffer.toCGImage() else {
                    DispatchQueue.main.async { completion(roughFallbackCount(polygon: polygon)) }
                    return
                }
                let count = countBlobs(in: mask, croppedToPolygon: polygon)
                DispatchQueue.main.async { completion(max(count, 1)) }
            } catch {
                DispatchQueue.main.async { completion(roughFallbackCount(polygon: polygon)) }
            }
        }
    }

    private static func roughFallbackCount(polygon: [CGPoint]) -> Int {
        let zone = Zone(name: "_tmp", polygonPoints: polygon)
        return max(1, Int(zone.areaRatio / 0.04))
    }

    private static func countBlobs(in mask: CGImage, croppedToPolygon polygon: [CGPoint]) -> Int {
        let width = mask.width
        let height = mask.height
        guard let data = mask.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else { return 0 }
        let bytesPerRow = mask.bytesPerRow

        var visited = Array(repeating: false, count: width * height)
        let threshold: UInt8 = 110
        var blobCount = 0

        func isInsidePolygon(_ x: Int, _ y: Int) -> Bool {
            let point = CGPoint(x: Double(x) / Double(width), y: Double(y) / Double(height))
            return polygon.contains(point: point)
        }

        func isLit(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, x < width, y >= 0, y < height else { return false }
            let pixel = ptr[y * bytesPerRow + x]
            return pixel > threshold
        }

        for y in stride(from: 0, to: height, by: 2) {
            for x in stride(from: 0, to: width, by: 2) {
                let idx = y * width + x
                if visited[idx] || !isLit(x, y) || !isInsidePolygon(x, y) { continue }
                blobCount += 1
                var stack = [(x, y)]
                while let (cx, cy) = stack.popLast() {
                    let cIdx = cy * width + cx
                    if cx < 0 || cx >= width || cy < 0 || cy >= height { continue }
                    if visited[cIdx] { continue }
                    if !isLit(cx, cy) { continue }
                    visited[cIdx] = true
                    stack.append((cx + 2, cy))
                    stack.append((cx - 2, cy))
                    stack.append((cx, cy + 2))
                    stack.append((cx, cy - 2))
                }
            }
        }
        return blobCount
    }

    static func suggestSplit(polygon: [CGPoint], into count: Int) -> [[CGPoint]] {
        guard count > 1, polygon.count >= 3 else { return [polygon] }
        let minX = polygon.map(\.x).min() ?? 0
        let maxX = polygon.map(\.x).max() ?? 1
        let minY = polygon.map(\.y).min() ?? 0
        let maxY = polygon.map(\.y).max() ?? 1

        let cols = Int(ceil(sqrt(Double(count))))
        let rows = Int(ceil(Double(count) / Double(cols)))
        let cellWidth = (maxX - minX) / CGFloat(cols)
        let cellHeight = (maxY - minY) / CGFloat(rows)

        var results: [[CGPoint]] = []
        for r in 0..<rows {
            for c in 0..<cols {
                guard results.count < count else { break }
                let x0 = minX + CGFloat(c) * cellWidth
                let y0 = minY + CGFloat(r) * cellHeight
                let cell = [
                    CGPoint(x: x0, y: y0),
                    CGPoint(x: x0 + cellWidth, y: y0),
                    CGPoint(x: x0 + cellWidth, y: y0 + cellHeight),
                    CGPoint(x: x0, y: y0 + cellHeight),
                ]
                results.append(cell)
            }
        }
        return results
    }
}

private extension Array where Element == CGPoint {
    func contains(point: CGPoint) -> Bool {
        guard count >= 3 else { return false }
        var inside = false
        var j = count - 1
        for i in 0..<count {
            let pi = self[i], pj = self[j]
            if (pi.y > point.y) != (pj.y > point.y) {
                let slope = (point.y - pi.y) / (pj.y - pi.y) * (pj.x - pi.x) + pi.x
                if point.x < slope { inside.toggle() }
            }
            j = i
        }
        return inside
    }
}

private extension CVPixelBuffer {
    func toCGImage() throws -> CGImage? {
        let ciImage = CIImage(cvPixelBuffer: self)
        let context = CIContext()
        return context.createCGImage(ciImage, from: ciImage.extent)
    }
}
