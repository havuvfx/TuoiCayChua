import SwiftUI

/// Canvas cho người dùng khoanh vùng (đa giác) trực tiếp trên ảnh ban công / ảnh vệ tinh.
struct ZoneDrawView: View {
    let image: UIImage
    @Binding var polygon: [CGPoint]
    /// Khi true, đa giác đã được chốt (bấm "Hoàn tất khoanh vùng") — không nhận thêm điểm từ việc chạm nhầm.
    var isLocked: Bool = false

    @State private var canvasSize: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)

                Canvas { context, size in
                    guard polygon.count > 0 else { return }
                    var path = Path()
                    let points = polygon.map { denormalize($0, in: size) }
                    path.move(to: points[0])
                    for p in points.dropFirst() { path.addLine(to: p) }
                    if polygon.count >= 3 { path.closeSubpath() }
                    context.stroke(path, with: .color(.green), lineWidth: 3)
                    context.fill(path, with: .color(.green.opacity(0.25)))

                    for p in points {
                        let dot = Path(ellipseIn: CGRect(x: p.x - 5, y: p.y - 5, width: 10, height: 10))
                        context.fill(dot, with: .color(.green))
                    }
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { location in
                guard !isLocked else { return }
                canvasSize = geo.size
                polygon.append(normalize(location, in: geo.size))
            }
            .onAppear { canvasSize = geo.size }
        }
    }

    private func normalize(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: point.x / size.width, y: point.y / size.height)
    }

    private func denormalize(_ point: CGPoint, in size: CGSize) -> CGPoint {
        CGPoint(x: point.x * size.width, y: point.y * size.height)
    }
}

/// Phiên bản chỉ xem (không chỉnh sửa), dùng ở trang chi tiết khu vực.
struct ZoneDrawOverlayView: View {
    let image: UIImage
    let polygon: [CGPoint]

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: geo.size.width, height: geo.size.height)

                Canvas { context, size in
                    guard polygon.count >= 3 else { return }
                    var path = Path()
                    let points = polygon.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                    path.move(to: points[0])
                    for p in points.dropFirst() { path.addLine(to: p) }
                    path.closeSubpath()
                    context.stroke(path, with: .color(.green), lineWidth: 3)
                    context.fill(path, with: .color(.green.opacity(0.2)))
                }
            }
        }
    }
}
