import Foundation

/// Ngân hàng câu nhắc "cục súc" kiểu Duolingo — hài hước, mắng nhẹ, không thô tục quá đà.
/// Chọn theo mức độ nghiêm trọng (Zone.Severity) để câu chữ leo thang đúng mức.
enum RoastMessages {

    // Dùng positional specifier (%1$@, %2$d) để thứ tự %@/%d trong câu không phụ thuộc
    // thứ tự tham số truyền vào — tránh lệch kiểu String/Int khi câu đổi trật tự.

    static let mild: [String] = [
        "%1$@ đang chờ bạn từng giây. Tưới đi, đừng để nó tủi thân.",
        "%1$@ quá hạn tưới rối đó. Bận gì mà bận, cầm cái bình lên!",
        "1 ngày trôi qua, %1$@ vẫn đang nhì n bạn chờ nước. Đừng vô tâm vậy chứ.",
        "%1$@ nhắn: \"Chủ ơi tưới con đi, con khát.\" Nghe thấy chưa?",
    ]

    static let bad: [String] = [
        "%1$@ đã %2$d ngày chưa được tưới. Cây nó cũng có cảm xúc, bạn biết không?",
        "Bạn lướt điện thoại bao lâu rối mà không tưới %1$@ %2$d ngày nay vậy?",
        "%1$@ đang héo từng chút vì bị bạn bỏ bê %2$d ngày. Vui lòng xử lý trước khi quá muộn.",
        "%2$d ngày không một giọt nước cho %1$@. Bạn nuôi cây hay nuôi... hy vọng?",
    ]

    static let critical: [String] = [
        "%1$@ đã %2$d ngày không có giọt nước nào — nó đang héo úa thật sự rối đó!",
        "BÁO ĐỌNG: %1$@ sắp thành cây khô %2$d ngày tuổi. Cứu nó trước khi quá trễ!",
        "%2$d ngày rối, %1$@ đang nghĩ bạn bỏ rơi nó. Đừng để nó nghĩ đúng.",
        "%1$@ héo khô sau %2$d ngày bị bạn \"quên\". Đây không phải lỗi của cây, là lỗi của bạn.",
    ]

    /// Trả về 1 câu nhắc ngẫu nhiên, điền sẵn tên khu vực và số ngày.
    static func message(for zone: Zone) -> String {
        let days = zone.daysSinceWatered
        switch zone.severity {
        case .ok:
            return "\(zone.name) vẫn ổn, cứ yên tâm."
        case .mild:
            let template = mild.randomElement() ?? mild[0]
            return String(format: template, zone.name, days)
        case .bad:
            let template = bad.randomElement() ?? bad[0]
            return String(format: template, zone.name, days)
        case .critical:
            let template = critical.randomElement() ?? critical[0]
            return String(format: template, zone.name, days)
        }
    }
}
