import SwiftUI
import UIKit

/// Được AppsTab dùng (app: mở trang chính / danh sách phím tắt).
/// Màn hình NutNoi hiện tại không có tab nên biến này chỉ để giữ tương thích khi biên dịch.
final class TabRouter: ObservableObject {
    static let shared = TabRouter()
    @Published var tab: Int = 0
}

struct RootView: View {
    @State private var running = false
    @State private var notice: String? = nil
    @State private var autoStarted = false
    @State private var diagText = ""
    @State private var copied = false
    // NutNoi 0.2.7: công tắc trong app = ẨN/HIỆN từng nút nổi (không phải bật/tắt chức năng).
    @State private var showTele = BallSettings.bool("ShowTeleBall", default: true)
    @State private var showFreeze = BallSettings.bool("ShowFreezeBall", default: true)
    @State private var showGhost = BallSettings.bool("ShowGhostBall", default: true)
    // NutNoi 0.2.19: bỏ "FREEZE kiểu" (người dùng yêu cầu) — FREEZE luôn kiểu giữ tay.
    // NutNoi 0.2.14: khóa vị trí cho TELE / GHOST.
    @State private var lockTele = BallSettings.bool("LockTeleBall", default: false)
    @State private var lockGhost = BallSettings.bool("LockGhostBall", default: false)
    @State private var lockFreeze = BallSettings.bool("LockFreezeBall", default: false)
    // 0.2.45: hướng khung nút nổi - tự động / dọc / ngang.
    @State private var orientMode = BallSettings.string("HudOrientationMode", default: "auto")
    // NutNoi 0.2.5: chỉnh to/nhỏ nút FREEZE nổi.
    @State private var freezeSize: Double = BallSettings.double("FreezeBallSize", default: 60)

    var body: some View {
        NavigationView {
            ScrollView {
            VStack(spacing: 18) {
                Image(systemName: "circle.circle.fill")
                    .font(.system(size: 72))
                    .foregroundColor(running ? .green : .red)

                Text("NutNoi")
                    .font(.system(size: 34, weight: .bold))

                Text("Nút nổi trên mọi ứng dụng")
                    .font(.headline)
                    .foregroundColor(.secondary)

                Toggle(isOn: Binding(
                    get: { running },
                    set: { want in setRunning(want) }
                )) {
                    Text(running ? "Đang BẬT" : "Đang TẮT")
                        .font(.system(size: 18, weight: .semibold))
                }
                .padding(16)
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(14)

                if let notice = notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundColor(.red)
                        .multilineTextAlignment(.center)
                }

                // NutNoi 0.2.7: công tắc = ẩn/hiện nút nổi trên màn hình.
                VStack(alignment: .leading, spacing: 10) {
                    Text("Hiện nút trên màn hình").font(.headline)
                    showRow("TELE", isOn: $showTele, key: "ShowTeleBall")
                    showRow("FREEZE", isOn: $showFreeze, key: "ShowFreezeBall")
                    showRow("GHOST", isOn: $showGhost, key: "ShowGhostBall")
                    // 0.2.19: khóa VỊ TRÍ — nút vẫn bấm được, chỉ không kéo đi được.
                    prefRow("Khóa TELE", isOn: $lockTele,
                            onText: "KHÓA", offText: "MỞ", key: "LockTeleBall")
                    prefRow("Khóa GHOST", isOn: $lockGhost,
                            onText: "KHÓA", offText: "MỞ", key: "LockGhostBall")
                    prefRow("Khóa FREEZE", isOn: $lockFreeze,
                            onText: "KHÓA", offText: "MỞ", key: "LockFreezeBall")
                    // NutNoi 0.2.5: chỉnh to/nhỏ nút FREEZE nổi (lưu lại, áp dụng ngay).
                    // 0.2.45: chọn tay hướng màn hình khi vào game xoay ngang nút bị lệch.
                    HStack {
                        Text("Hướng màn hình")
                        Spacer()
                        Text(orientMode == "auto" ? "TỰ ĐỘNG"
                             : (orientMode == "landscape" ? "NGANG" : "DỌC")).bold()
                    }
                    .padding(.vertical, 10)
                    .padding(.horizontal, 12)
                    .background(Color(UIColor.tertiarySystemBackground))
                    .cornerRadius(10)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        orientMode = (orientMode == "auto") ? "landscape"
                            : ((orientMode == "landscape") ? "portrait" : "auto")
                        BallSettings.set(orientMode, "HudOrientationMode")
                        BallSettings.notifyReload()
                    }
                    HStack {
                        Text("Cỡ nút FREEZE")
                        Slider(value: $freezeSize, in: 40...100, step: 2, onEditingChanged: { editing in
                            if !editing {
                                BallSettings.set(freezeSize, "FreezeBallSize")
                                BallSettings.notifyReload()
                            }
                        })
                        Text("\(Int(freezeSize))")
                            .font(.footnote)
                            .frame(width: 30)
                    }
                }
                .padding(16)
                .background(Color(UIColor.secondarySystemBackground))
                .cornerRadius(14)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Cách dùng").font(.headline)
                    Text("1. Bật công tắc trên. Nút tròn sẽ hiện trên mọi app.")
                    Text("2. 3 nút TELE / FREEZE / GHOST: chạm để bật/tắt. Freeze tự tắt sau 2,5 giây. Kéo nút đi chỗ khác được.")
                    Text("3. Công tắc phía trên chỉ để ẩn/hiện từng nút.")
                }
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.top, 6)

                if !diagText.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text("Nhật ký đường hầm VPN").font(.footnote).bold()
                            Spacer()
                            Button(copied ? "Đã sao chép ✓" : "Sao chép nhật ký") {
                                UIPasteboard.general.string = diagText
                                copied = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 2) { copied = false }
                            }
                            .font(.footnote)
                            if #available(iOS 16.0, *) {
                                ShareLink(item: diagText) {
                                    Text("Chia sẻ")
                                }
                                .font(.footnote)
                            } else {
                                Button("Chia sẻ") {
                                    UIPasteboard.general.string = diagText
                                    if let url = URL(string: "tg://msg?text=" + (diagText.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "")) {
                                        UIApplication.shared.open(url)
                                    }
                                }
                                .font(.footnote)
                            }
                        }
                        ScrollView {
                            Text(diagText)
                                .font(.system(size: 10, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(maxHeight: 200)
                    }
                    .padding(8)
                    .background(Color(UIColor.secondarySystemBackground))
                    .cornerRadius(10)
                }

                Spacer()
            }
            .padding(24)
            .navigationBarHidden(true)
            }
        }
        .navigationViewStyle(.stack)
        .onAppear {
            BallSettings.set(64.0, "BallSize")
            BallSettings.set(false, "IdleDim")
            running = IsHUDEnabledBridger()
            if !autoStarted {
                autoStarted = true
                setRunning(true)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                diagText = NNCollectTunnelLogs() ?? ""
            }
        }
    }

    /// 0.2.7: một hàng ẩn/hiện — bấm vào đâu trong hàng cũng ăn.
    private func showRow(_ title: String, isOn: Binding<Bool>, key: String) -> some View {
        prefRow(title, isOn: isOn, onText: "HIỆN", offText: "ẨN", key: key)
    }

    /// 0.2.12: hàng chọn cài đặt chung (nhãn phải/trái tùy ý).
    private func prefRow(_ title: String, isOn: Binding<Bool>,
                         onText: String, offText: String, key: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(isOn.wrappedValue ? onText : offText).bold()
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color(UIColor.tertiarySystemBackground))
        .cornerRadius(10)
        .contentShape(Rectangle())
        .onTapGesture {
            isOn.wrappedValue.toggle()
            BallSettings.set(isOn.wrappedValue, key)
            BallSettings.notifyReload()
        }
    }

    private func setRunning(_ want: Bool) {
        running = want
        notice = nil
        SetHUDEnabledBridger(want)
        NNSetDelayEnabled(want)
        var tries = 0
        func poll() {
            tries += 1
            let real = IsHUDEnabledBridger()
            if real == want {
                running = real
                return
            }
            if tries >= 16 {
                running = real
                notice = want
                    ? "Nút nổi chưa lên. Thử tắt rồi bật lại công tắc."
                    : "Nút nổi chưa tắt hẳn. Thử lại một lần nữa."
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { poll() }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { poll() }
    }
}
