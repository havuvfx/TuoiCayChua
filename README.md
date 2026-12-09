# PlantWaterApp — Quản lý tưới cây (iOS, SwiftUI, chạy local)

Toàn bộ app chạy trên máy, không có backend, không đồng bộ server — đúng mục tiêu "mỗi người tự xây hệ thống vườn của mình".

## Cấu trúc code (đã viết đầy đủ trong PlantWaterApp/)

```
PlantWaterApp/
  PlantWaterApp.swift            # App entry, xin quyền thông báo, đăng ký background refresh
  Models/
    Zone.swift                   # Model khu vực: đa giác, lịch sử tưới, mức độ nghiêm trọng, màu care-level
  Services/
    ZoneStore.swift               # Lưu local (JSON + ảnh trong Documents), CRUD, checklist hôm nay
    RoastMessages.swift           # Ngân hàng câu nhắc cục súc/hài hước kiểu Duolingo (3 mức độ)
    NotificationManager.swift     # Thông báo local hàng ngày + BGTaskScheduler để số ngày luôn đúng
    PlantEstimator.swift          # Ước lượng số cây (Vision saliency) + gợi ý chia khu vực theo diện tích
    LocationSnapshotProvider.swift# Chụp ảnh vệ tinh vị trí hiện tại qua MapKit (không cần key Google)
  Views/
    RootView.swift                # Tab Checklist / Bản đồ
    ZoneListView.swift            # Checklist hôm nay, bấm tích để đánh dấu đã tưới
    OverviewMapView.swift         # Bản đồ tổng thể: xanh/vàng/đỏ theo mức chăm tưới 14 ngày
    AddZoneView.swift             # Chọn ảnh hoặc ảnh vệ tinh, khoanh vùng, ước lượng cây, lưu khu vực
    ZoneDrawView.swift            # Canvas khoanh đa giác trên ảnh (thêm điểm bằng chạm)
    ZoneDetailView.swift          # Chi tiết khu vực, lịch sử 14 ngày, sửa chu kỳ tưới, xoá
```

## Những quyết định quan trọng

- **Ảnh vệ tinh dùng MapKit (Apple), không dùng Google Maps API** — để không cần xin API key /
  thanh toán cho Google, vẫn đúng yêu cầu "chụp ảnh vệ tinh vị trí đang đứng", và khớp tinh thần
  "chạy local trên máy" (chỉ cần quyền vị trí, không cần server riêng của app).
- **Nhận diện số cây trên ảnh là heuristic** (Vision saliency + đếm vùng sáng liên thông trong
  vùng khoanh), không phải model AI nhận diện cây thật. Đây là chỗ nên thay bằng 1 CoreML model
  huấn luyện riêng (YOLO/segmentation) nếu cần độ chính xác cao hơn — phần còn lại của app không
  cần đổi gì, chỉ thay nội dung hàm `PlantEstimator.estimatePlantCount`.
- **Diện tích** tính theo tỉ lệ % của khung ảnh (công thức Shoelace trên đa giác chuẩn hoá), vì
  không có thước đo thực tế trừ khi người dùng tự nhập diện tích tổng để quy đổi.
- **Thông báo "cục súc"**: 3 mức độ nghiêm trọng (nhắc nhẹ / mắng / báo động đỏ) dựa trên số ngày
  quá hạn so với chu kỳ mục tiêu của từng khu vực, random trong ngân hàng câu ở `RoastMessages.swift`
  để không bị lặp từ.
- **Bản đồ tổng thể**: màu tính theo `careScore14d` = số lần tưới thực tế / số lần kỳ vọng trong
  14 ngày gần nhất (xanh ≥ 0.7, vàng ≥ 0.35, còn lại đỏ).

## Build & chạy thử qua GitHub Actions (không cần máy Mac)

Repo này có `.github/workflows/ios-ci.yml`: mỗi lần push, GitHub chạy máy macOS thật (miễn phí),
dùng XcodeGen sinh project từ `project.yml`, build cho iOS Simulator, cài + chạy app, chụp
screenshot làm bằng chứng — tự động, không cần Xcode trên máy bạn.

## Nếu có máy Mac và muốn mở bằng Xcode tay

1. Tạo project mới: File → New → Project → iOS App → SwiftUI, đặt tên `PlantWaterApp`.
2. Kéo toàn bộ các file trong `PlantWaterApp/PlantWaterApp/` (Models, Services, Views,
   PlantWaterApp.swift) vào project đó, bỏ file `ContentView.swift` mặc định Xcode tạo sẵn.
3. Thêm các quyền vào Info.plist như đã khai trong `project.yml`.
4. Build target tối thiểu iOS 17.
