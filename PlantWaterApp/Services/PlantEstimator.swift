import Foundation
import Vision
import UIKit
import CoreGraphics

/// Ước lượng số cây và gợi ý chia khu vực theo diện tích từ 1 ảnh (ảnh chụp ban công hoặc ảnh vệ tinh).
///
/// LƯU Ý: đây là heuristic dựa trên Vision saliency + đếm vùng liên thông nổi bật trong đa giác
/// người dùng khoanh — không phải nhận diện "cây" thật sự. Để chính xác (phân biệt chậu cây,
/// loại cây...) cần huấn luyện 1 model CoreML riêng (ví dụ YOLO/segmentation fine-tune trên ảnh
/// cây cảnh) rồi thay thế hàm `estimatePlants` bên dưới — phần còn lại của app không cần đổi.
enum PlantEstimator {

    /// Kết quả ước lượng: số cây + vị trí tâm từng "đốm" phát hiện được, toạ độ chuẩn hoá 0...1
    /// theo khung ảnh gốc — dùng để vẽ điểm đánh dấu lên ảnh cho người dùng xem.
    struct PlantEstimate {
        let count: Int
        let points: [CGPoint]
    }

    /// Đếm thô số "đốm" nổi bật (khả năng là cụm lá/chậu cây) trong vùng đa giác đã khoanh.
    static func estimatePlants(in image: UIImage, polygon: [CGPoint], completion: @escaping (PlantEstimate) -> Void) {
        guard let cgImage = image.cgImage, polygon.count >= 3 else {
            completion(PlantEstimate(count: 0, points: []))
            return
        }

        let request = VNGenerateAttentionBasedSaliencyImageRequest()
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])

        DispatchQueue.global(qos: .userInitiated).async {
            do {
                try handler.perform([request])
                guard let observation = request.results?.first,
                      let mask = try? observation.pixelBuffer.toCGImage() else {
                    let fallback = roughFallbackCount(polygon: polygon)
                    DispatchQueue.main.async { completion(PlantEstimate(count: fallback, points: [])) }
                    return
                }
                let blobs = countBlobs(in: mask, croppedToPolygon: polygon)
                DispatchQueue.main.async {
                    completion(PlantEstimate(count: max(blobs.count, 1), points: blobs.points))
                }
            } catch {
                let fallback = roughFallbackCount(polygon: polygon)
                DispatchQueue.main.async { completion(PlantEstimate(count: fallback, points: [])) }
            }
        }
    }

    /// Khi Vision không chạy được (ví dụ ảnh quá nhỏ/đơn giản): ước lượng thô theo diện tích khoanh.
    private static func roughFallbackCount(polygon: [CGPoint]) -> Int {
        let zone = Zone(name: "_tmp", polygonPoints: polygon)
        // Quy ước thô: mỗi 4% diện tích ảnh ~ 1 cây, tối thiểu 1.
        return max(1, Int(zone.areaRatio / 0.04))
    }

    /// Đếm số vùng sáng (liên thông) trong mask saliency, chỉ tính phần nằm trong đa giác,
    /// và trả về luôn tâm từng vùng (chuẩn hoá 0...1 theo khung ảnh gốc) để vẽ điểm đánh dấu.
    private static func countBlobs(in mask: CGImage, croppedToPolygon polygon: [CGPoint]) -> (count: Int, points: [CGPoint]) {
        let width = mask.width
        let height = mask.height
        guard let data = mask.dataProvider?.data,
              let ptr = CFDataGetBytePtr(data) else { return (0, []) }
        let bytesPerRow = mask.bytesPerRow

        var visited = Array(repeating: false, count: width * height)
        let threshold: UInt8 = 110
        var centers: [CGPoint] = []

        func isInsidePolygon(_ x: Int, _ y: Int) -> Bool {
            let point = CGPoint(x: Double(x) / Double(width), y: Double(y) / Double(height))
            return polygon.contains(point: point)
        }

        func isLit(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, x < width, y >= 0, y < height else { return false }
            let pixel = ptr[y * bytesPerRow + x]
            return pixel > threshold
        }

        for y in stride(from: 0, to: height, by: 2) {       // bước nhảy 2px cho nhanh
            for x in stride(from: 0, to: width, by: 2) {
                let idx = y * width + x
                if visited[idx] || !isLit(x, y) || !isInsidePolygon(x, y) { continue }
                // Flood fill đơn giản (giới hạn độ sâu bằng stack) để đánh dấu cả cụm, gom tâm cụm.
                var stack = [(x, y)]
                var sumX = 0, sumY = 0, pixelCount = 0
                while let (cx, cy) = stack.popLast() {
                    let cIdx = cy * width + cx
                    if cx < 0 || cx >= width || cy < 0 || cy >= height { continue }
                    if visited[cIdx] { continue }
                    if !isLit(cx, cy) { continue }
                    visited[cIdx] = true
                    sumX += cx
                    sumY += cy
                    pixelCount += 1
                    stack.append((cx + 2, cy))
                    stack.append((cx - 2, cy))
                    stack.append((cx, cy + 2))
                    stack.append((cx, cy - 2))
                }
                if pixelCount > 0 {
                    let centerX = Double(sumX) / Double(pixelCount) / Double(width)
                    let centerY = Double(sumY) / Double(pixelCount) / Double(height)
                    centers.append(CGPoint(x: centerX, y: centerY))
                }
            }
        }
        return (centers.count, centers)
    }

    /// Gợi ý chia khu vực lớn thành `count` khu vực nhỏ bằng lưới đều trong bounding box của đa giác gốc.
    /// Người dùng có thể kéo lại từng khu vực nhỏ sau khi app gợi ý.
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
    /// Kiểm tra điểm có nằm trong đa giác (ray casting), toạ độ chuẩn hoá 0...1.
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
