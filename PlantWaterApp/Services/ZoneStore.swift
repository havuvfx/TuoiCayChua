import Foundation
import UIKit

/// Lưu trữ toàn bộ khu vực cây của người dùng, 100% local (JSON + ảnh trong Documents).
/// Không có server, không đồng bộ — đúng mục tiêu "app personalize, chạy local trên máy".
@MainActor
final class ZoneStore: ObservableObject {
    @Published private(set) var zones: [Zone] = []

    private let fileManager = FileManager.default

    private var documentsURL: URL {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var zonesFileURL: URL {
        documentsURL.appendingPathComponent("zones.json")
    }
    private var imagesFolderURL: URL {
        let url = documentsURL.appendingPathComponent("ZoneImages", isDirectory: true)
        if !fileManager.fileExists(atPath: url.path) {
            try? fileManager.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }

    init() {
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: zonesFileURL) else {
            // Lần đầu mở app (chưa từng lưu file): tạo sẵn vài khu vực mẫu để Bản đồ vườn
            // không trống trơn, giúp demo (ví dụ trên Appetize) thấy ngay cụm cây + đường mòn.
            zones = Self.demoZones()
            save()
            return
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let decoded = try? decoder.decode([Zone].self, from: data) {
            zones = decoded
        }
    }

    /// 3 khu vực mẫu, mỗi khu ở một mức chăm tưới khác nhau (xanh/vàng/đỏ) và preset khác nhau,
    /// để màn "Bản đồ vườn" hiện đủ 3 kiểu cụm cây + badge ⭐/❗ ngay từ lần mở đầu tiên.
    private static func demoZones() -> [Zone] {
        let now = Date()
        func daysAgo(_ n: Double) -> Date { now.addingTimeInterval(-n * 86_400) }
        let square: [CGPoint] = [
            CGPoint(x: 0.2, y: 0.2), CGPoint(x: 0.8, y: 0.2),
            CGPoint(x: 0.8, y: 0.8), CGPoint(x: 0.2, y: 0.8)
        ]

        let fruitTree = Zone(
            name: "Vườn cây ăn trái",
            polygonPoints: square,
            estimatedPlantCount: 6,
            wateringIntervalTargetDays: 2,
            wateringHistory: [now, daysAgo(2), daysAgo(4), daysAgo(6), daysAgo(8), daysAgo(10), daysAgo(12)],
            createdAt: daysAgo(20),
            presetType: .fruitTree
        )

        let vegetable = Zone(
            name: "Giàn rau",
            polygonPoints: square,
            estimatedPlantCount: 10,
            wateringIntervalTargetDays: 2,
            wateringHistory: [daysAgo(3), daysAgo(7), daysAgo(11)],
            createdAt: daysAgo(14),
            presetType: .vegetable
        )

        let industrial = Zone(
            name: "Rẫy mía",
            polygonPoints: square,
            estimatedPlantCount: 20,
            wateringIntervalTargetDays: 2,
            wateringHistory: [daysAgo(10)],
            createdAt: daysAgo(18),
            presetType: .industrial
        )

        return [fruitTree, vegetable, industrial]
    }

    func save() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(zones) else { return }
        try? data.write(to: zonesFileURL, options: .atomic)
    }

    @discardableResult
    func addZone(name: String, image: UIImage?, polygonPoints: [CGPoint], estimatedPlantCount: Int, intervalDays: Int, presetType: Zone.PlantPreset = .fruitTree) -> Zone {
        var fileName: String?
        if let image {
            fileName = saveImage(image)
        }
        let zone = Zone(
            name: name,
            imageFileName: fileName,
            polygonPoints: polygonPoints,
            estimatedPlantCount: estimatedPlantCount,
            wateringIntervalTargetDays: intervalDays,
            presetType: presetType
        )
        zones.append(zone)
        save()
        NotificationManager.shared.refreshDailyNotifications(for: zones)
        return zone
    }

    /// Thay ảnh của khu vực (xoá ảnh cũ nếu có), dùng trong ô xem ảnh trên Bản đồ vườn.
    func replaceImage(for zone: Zone, with image: UIImage) {
        guard let idx = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        if let oldFileName = zones[idx].imageFileName {
            try? fileManager.removeItem(at: imagesFolderURL.appendingPathComponent(oldFileName))
        }
        zones[idx].imageFileName = saveImage(image)
        save()
    }

    /// Xoá ảnh của khu vực, không xoá khu vực.
    func deleteImage(for zone: Zone) {
        guard let idx = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        if let fileName = zones[idx].imageFileName {
            try? fileManager.removeItem(at: imagesFolderURL.appendingPathComponent(fileName))
        }
        zones[idx].imageFileName = nil
        save()
    }

    /// Đổi preset cây cho khu vực — dùng khi người dùng chạm cụm cây trên Bản đồ vườn để đổi loại.
    func updatePreset(for zone: Zone, to preset: Zone.PlantPreset) {
        guard let idx = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        zones[idx].presetType = preset
        save()
    }

    func update(_ zone: Zone) {
        guard let idx = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        zones[idx] = zone
        save()
        NotificationManager.shared.refreshDailyNotifications(for: zones)
    }

    func removeZone(_ zone: Zone) {
        if let fileName = zone.imageFileName {
            try? fileManager.removeItem(at: imagesFolderURL.appendingPathComponent(fileName))
        }
        zones.removeAll { $0.id == zone.id }
        save()
        NotificationManager.shared.refreshDailyNotifications(for: zones)
    }

    /// Bấm tích "đã tưới" — khu vực biến mất khỏi checklist hôm nay.
    func markWatered(_ zone: Zone, at date: Date = Date()) {
        guard let idx = zones.firstIndex(where: { $0.id == zone.id }) else { return }
        zones[idx].wateringHistory.append(date)
        save()
        NotificationManager.shared.refreshDailyNotifications(for: zones)
    }

    func image(for zone: Zone) -> UIImage? {
        guard let fileName = zone.imageFileName else { return nil }
        return UIImage(contentsOfFile: imagesFolderURL.appendingPathComponent(fileName).path)
    }

    private func saveImage(_ image: UIImage) -> String? {
        let fileName = "\(UUID().uuidString).jpg"
        guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
        try? data.write(to: imagesFolderURL.appendingPathComponent(fileName))
        return fileName
    }

    var zonesNeedingWaterToday: [Zone] {
        zones
            .filter { $0.isOverdue }
            .sorted { $0.severity > $1.severity }
    }

    var zonesWateredToday: [Zone] {
        let calendar = Calendar.current
        return zones.filter { zone in
            guard let last = zone.lastWateredDate else { return false }
            return calendar.isDateInToday(last)
        }
    }
}
