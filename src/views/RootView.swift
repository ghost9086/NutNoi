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

    var body: some View {
        NavigationView {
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

                VStack(alignment: .leading, spacing: 8) {
                    Text("Cách dùng").font(.headline)
                    Text("1. Bật công tắc trên. Nút tròn sẽ hiện trên mọi app.")
                    Text("2. Bấm nút tròn để đổi BẬT / TẮT.")
                    Text("3. Giữ nút tròn kéo để di chuyển.")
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

    private func setRunning(_ want: Bool) {
        running = want
        notice = nil
        SetHUDEnabledBridger(want)
        NNSetDelayEnabled(want)
        if want {
            NNStartVPN()
        } else {
            NNStopVPN()
        }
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
