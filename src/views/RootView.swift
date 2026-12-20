import SwiftUI
import UIKit
import Darwin

/// Gửi MỘT dòng lệnh sang chương trình Python trên máy tính (fake lag).
/// Ví dụ: "TELE_ON", "GHOST_OFF", "FREEZE_ON". Chạy ở nền để app không bị đứng.
func nnSendLineToPC(_ line: String, ip: String, port: UInt16,
                    completion: @escaping (String) -> Void) {
    DispatchQueue.global(qos: .userInitiated).async {
        var result = "Chưa gửi được"
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        if fd >= 0 {
            var tv = timeval(tv_sec: 3, tv_usec: 0)
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = port.bigEndian
            addr.sin_addr.s_addr = inet_addr(ip)
            let rc = withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                    connect(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
            if rc == 0 {
                let msg = line + "\n"
                if msg.withCString({ send(fd, $0, strlen($0), 0) }) > 0 {
                    var buf = [UInt8](repeating: 0, count: 128)
                    let n = recv(fd, &buf, buf.count - 1, 0)
                    if n > 0 {
                        result = String(bytes: buf.prefix(Int(n)), encoding: .utf8)?
                            .trimmingCharacters(in: .whitespacesAndNewlines) ?? "OK"
                    } else {
                        result = "Đã gửi (máy tính không trả lời)"
                    }
                } else {
                    result = "Không gửi được dữ liệu"
                }
            } else {
                result = "Không kết nối được tới máy tính"
            }
            close(fd)
        }
        DispatchQueue.main.async { completion(result) }
    }
}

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
    // NutNoi 0.2.2: công tắc Tele/Ghost/Freeze chuyển từ nút nổi vào đây.
    @State private var pcIP = UserDefaults.standard.string(forKey: "PCIP") ?? "192.168.1.6"
    @State private var pcReply = ""
    @State private var teleOn = false
    @State private var ghostOn = false
    @State private var freezeOn = false
    // NutNoi 0.2.5: chỉnh to/nhỏ nút FREEZE nổi.
    @State private var freezeSize: Double = BallSettings.double("FreezeBallSize", default: 60)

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

                // NutNoi 0.2.2: điều khiển chương trình fake lag trên máy tính.
                VStack(alignment: .leading, spacing: 10) {
                    Text("Điều khiển máy tính (fake lag)").font(.headline)
                    HStack {
                        Text("IP máy tính")
                        TextField("192.168.1.6", text: $pcIP)
                            .keyboardType(.decimalPad)
                            .textFieldStyle(.roundedBorder)
                    }
                    // 0.2.6: cả hàng bấm được (trước đây chỉ viên công tắc nhỏ mới ăn).
                    pcRow("TELE", isOn: $teleOn, onLine: "TELE_ON", offLine: "TELE_OFF")
                    pcRow("GHOST", isOn: $ghostOn, onLine: "GHOST_ON", offLine: "GHOST_OFF")
                    pcRow("FREEZE", isOn: $freezeOn, onLine: "FREEZE_ON", offLine: "FREEZE_OFF")
                    if !pcReply.isEmpty {
                        Text("Máy tính trả lời: \(pcReply)")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                    // NutNoi 0.2.5: chỉnh to/nhỏ nút FREEZE nổi (lưu lại, áp dụng ngay).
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
                .onChange(of: pcIP) { value in
                    UserDefaults.standard.set(value, forKey: "PCIP")
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Cách dùng").font(.headline)
                    Text("1. Bật công tắc trên. Nút tròn sẽ hiện trên mọi app.")
                    Text("2. Nút FRZ: giữ = lag, thả = hết lag. Kéo nút đi chỗ khác được.")
                    Text("3. Chạm cầu chính (APP) để mở lại app này.")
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

    /// 0.2.6: một hàng bật/tắt — bấm vào đâu trong hàng cũng ăn, không chỉ viên công tắc.
    private func pcRow(_ title: String, isOn: Binding<Bool>,
                       onLine: String, offLine: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(isOn.wrappedValue ? "BẬT" : "TẮT").bold()
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(Color(UIColor.tertiarySystemBackground))
        .cornerRadius(10)
        .contentShape(Rectangle())
        .onTapGesture {
            let want = !isOn.wrappedValue
            isOn.wrappedValue = want
            nnSendLineToPC(want ? onLine : offLine, ip: pcIP, port: 5555) { pcReply = $0 }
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
