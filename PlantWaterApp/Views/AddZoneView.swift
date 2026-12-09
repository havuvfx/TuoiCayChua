import SwiftUI
import PhotosUI

struct AddZoneView: View {
    @EnvironmentObject private var store: ZoneStore
    @Environment(\.dismiss) private var dismiss
    @StateObject private var locationProvider = LocationSnapshotProvider()

    @State private var pickerItem: PhotosPickerItem?
    @State private var sourceImage: UIImage?
    @State private var polygon: [CGPoint] = []
    @State private var pendingPolygons: [[CGPoint]] = []
    @State private var zoneName = ""
    @State private var intervalDays = 2
    @State private var estimatedCount = 0
    @State private var isEstimating = false
    @State private var splitCount = 1
    @State private var isLoadingSatellite = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Nguồn ảnh") {
                    PhotosPicker(selection: $pickerItem, matching: .images) {
                        Label("Chọn ảnh ban công / vườn", systemImage: "photo.on.rectangle")
                    }
                    Button {
                        captureSatellite()
                    } label: {
                        Label(isLoadingSatellite ? "Đang lấy ảnh vệ tinh..." : "Dùng ảnh vệ tinh vị trí hiện tại", systemImage: "location.viewfinder")
                    }
                    .disabled(isLoadingSatellite)
                }

                if let sourceImage {
                    Section("Khoanh vùng khu vực") {
                        ZoneDrawView(image: sourceImage, polygon: $polygon)
                            .frame(height: 280)
                        HStack {
                            Button("Xoá điểm cuối") {
                                if !polygon.isEmpty { polygon.removeLast() }
                            }
                            Spacer()
                            Button("Xoá hết") {
                                polygon.removeAll()
                            }
                        }
                        .font(.caption)
                    }

                    Section("Gợi ý chia theo diện tích") {
                        Stepper(value: $splitCount, in: 1...9) {
                            Text("Chia thành \(splitCount) khu vực nhỏ")
                        }
                        Button("Áp dụng gợi ý chia") {
                            pendingPolygons = PlantEstimator.suggestSplit(polygon: polygon, into: splitCount)
                        }
                        .disabled(polygon.count < 3)
                        if !pendingPolygons.isEmpty {
                            Text("Đã tạo \(pendingPolygons.count) khu vực gợi ý. Bấm \"Lưu tất cả khu vực gợi ý\" bên dưới, hoặc tiếp tục lưu khu vực đang khoanh ở trên như 1 khu vực.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Section("Thông tin khu vực") {
                        TextField("Tên khu vực (VD: Ban công A - góc trái)", text: $zoneName)
                        Stepper(value: $intervalDays, in: 1...14) {
                            Text("Chu kỳ tưới mục tiêu: \(intervalDays) ngày")
                        }
                        HStack {
                            Text("Số cây ước lượng")
                            Spacer()
                            if isEstimating {
                                ProgressView()
                            } else {
                                Text("\(estimatedCount)")
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Button("Tự động ước lượng số cây") {
                            estimatePlantCount()
                        }
                        .disabled(polygon.count < 3 || isEstimating)
                    }
                }
            }
            .navigationTitle("Thêm khu vực")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Huỷ") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Lưu") { saveZone() }
                        .disabled(sourceImage == nil || polygon.count < 3 || zoneName.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        sourceImage = image
                    }
                }
            }
        }
    }

    private func captureSatellite() {
        isLoadingSatellite = true
        locationProvider.captureSatelliteSnapshot { image in
            isLoadingSatellite = false
            if let image {
                sourceImage = image
            }
        }
    }

    private func estimatePlantCount() {
        guard let sourceImage else { return }
        isEstimating = true
        PlantEstimator.estimatePlantCount(in: sourceImage, polygon: polygon) { count in
            estimatedCount = count
            isEstimating = false
        }
    }

    private func saveZone() {
        guard let sourceImage else { return }
        let name = zoneName.trimmingCharacters(in: .whitespaces)

        if pendingPolygons.count > 1 {
            for (index, poly) in pendingPolygons.enumerated() {
                store.addZone(
                    name: "\(name) \(index + 1)",
                    image: sourceImage,
                    polygonPoints: poly,
                    estimatedPlantCount: max(1, estimatedCount / pendingPolygons.count),
                    intervalDays: intervalDays
                )
            }
        } else {
            store.addZone(
                name: name,
                image: sourceImage,
                polygonPoints: polygon,
                estimatedPlantCount: estimatedCount,
                intervalDays: intervalDays
            )
        }
        dismiss()
    }
}

#Preview {
    AddZoneView().environmentObject(ZoneStore())
}
