import Foundation
import CoreGraphics

/// Một khu vực trồng cây do người dùng tự khoanh (từ ảnh chụp hoặc ảnh vệ tinh vị trí hiện tại).
/// Toàn bộ dữ liệu lưu local trên máy, không có backend.
struct Zone: Identifiable, Codable, Equatable, Hashable {
    /// Preset loại cây cho khu vực — quyết định cụm hình vẽ trên "Bản đồ vườn".
    /// Người dùng chọn khi tạo khu vực, đổi lại bất cứ lúc nào bằng cách chạm vào cụm trên bản đồ.
    enum PlantPreset: String, Codable, CaseIterable, Identifiable, Hashable {
        case fruitTree, vegetable, industrial

        var id: String { rawValue }

        var displayName: String {
            switch self {
            case .fruitTree: return "Cây ăn trái"
            case .vegetable: return "Rau củ"
            case .industrial: return "Cây công nghiệp"
            }
        }
    }

    let id: UUID
    var name: String
    /// Tên file ảnh nguồn (ảnh chụp ban công hoặc ảnh vệ tinh), lưu trong Documents/ZoneImages
    var imageFileName: String?
    /// Các điểm đa giác người dùng khoanh, toạ độ chuẩn hoá 0...1 theo khung ảnh gốc
    var polygonPoints: [CGPoint]
    /// Số cây ước lượng (tự nhận diện hoặc người dùng tự sửa tay)
    var estimatedPlantCount: Int
    /// Chu kỳ tưới mục tiêu cho khu vực này (ngày). Mặc định 2 ngày.
    var wateringIntervalTargetDays: Int
    /// Lịch sử các lần đã tưới (mỗi lần bấm tích)
    var wateringHistory: [Date]
    var createdAt: Date
    var presetType: PlantPreset

    init(
        id: UUID = UUID(),
        name: String,
        imageFileName: String? = nil,
        polygonPoints: [CGPoint] = [],
        estimatedPlantCount: Int = 0,
        wateringIntervalTargetDays: Int = 2,
        wateringHistory: [Date] = [],
        createdAt: Date = Date(),
        presetType: PlantPreset = .fruitTree
    ) {
        self.id = id
        self.name = name
        self.imageFileName = imageFileName
        self.polygonPoints = polygonPoints
        self.estimatedPlantCount = estimatedPlantCount
        self.wateringIntervalTargetDays = wateringIntervalTargetDays
        self.wateringHistory = wateringHistory
        self.createdAt = createdAt
        self.presetType = presetType
    }

    enum CodingKeys: String, CodingKey {
        case id, name, imageFileName, polygonPoints, estimatedPlantCount
        case wateringIntervalTargetDays, wateringHistory, createdAt, presetType
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        imageFileName = try c.decodeIfPresent(String.self, forKey: .imageFileName)
        polygonPoints = try c.decode([CGPoint].self, forKey: .polygonPoints)
        estimatedPlantCount = try c.decode(Int.self, forKey: .estimatedPlantCount)
        wateringIntervalTargetDays = try c.decode(Int.self, forKey: .wateringIntervalTargetDays)
        wateringHistory = try c.decode([Date].self, forKey: .wateringHistory)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        // Khu vực tạo trước khi có preset: mặc định "Cây ăn trái" thay vì lỗi decode.
        presetType = try c.decodeIfPresent(PlantPreset.self, forKey: .presetType) ?? .fruitTree
    }

    /// Diện tích tương đối so với cả khung ảnh (0...1), tính bằng công thức Shoelace trên đa giác đã chuẩn hoá.
    /// Dùng để ước lượng % diện tích thực nếu người dùng nhập tổng diện tích khu vực lớn.
    var areaRatio: Double {
        guard polygonPoints.count >= 3 else { return 0 }
        var sum: Double = 0
        for i in 0..<polygonPoints.count {
            let p1 = polygonPoints[i]
            let p2 = polygonPoints[(i + 1) % polygonPoints.count]
            sum += Double(p1.x * p2.y - p2.x * p1.y)
        }
        return abs(sum) / 2.0
    }

    var lastWateredDate: Date? {
        wateringHistory.max()
    }

    var daysSinceWatered: Int {
        guard let last = lastWateredDate else {
            return Calendar.current.dateComponents([.day], from: createdAt, to: Date()).day ?? 0
        }
        return Calendar.current.dateComponents([.day], from: last, to: Date()).day ?? 0
    }

    var isOverdue: Bool {
        daysSinceWatered >= wateringIntervalTargetDays
    }

    enum Severity: Int, Comparable {
        case ok = 0
        case mild = 1
        case bad = 2
        case critical = 3

        static func < (lhs: Severity, rhs: Severity) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    var severity: Severity {
        let overdueBy = daysSinceWatered - wateringIntervalTargetDays
        if overdueBy < 0 { return .ok }
        if overdueBy <= 1 { return .mild }
        if daysSinceWatered >= 7 { return .critical }
        return .bad
    }

    /// Điểm "chăm chỉ tưới" trong 14 ngày gần nhất, dùng để tô màu trên bản đồ tổng thể.
    /// = số lần tưới thực tế / số lần tưới kỳ vọng theo chu kỳ mục tiêu.
    var careScore14d: Double {
        let window: Double = 14
        let cutoff = Date().addingTimeInterval(-window * 86_400)
        let actualWaterings = wateringHistory.filter { $0 >= cutoff }.count
        let expectedWaterings = max(1, Int(window) / max(1, wateringIntervalTargetDays))
        return min(1.0, Double(actualWaterings) / Double(expectedWaterings))
    }

    enum CareLevel: String {
        case green, yellow, red
    }

    var careLevel: CareLevel {
        let score = careScore14d
        if score >= 0.7 { return .green }
        if score >= 0.35 { return .yellow }
        return .red
    }
}
