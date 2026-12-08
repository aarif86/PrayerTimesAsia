import SwiftUI
import CoreImage.CIFilterBuiltins

/// First screen: a big code and a QR code. No typing with the remote.
struct TVPairView: View {
    let canSkip: Bool
    let onPlace: (TVPlace) -> Void
    let onSkip: () -> Void
    let onCancel: (() -> Void)?

    @State private var wait: TVPairing.Wait?
    @State private var offline = false
    private let gold = Color(red: 0.86, green: 0.7, blue: 0.3)

    var body: some View {
        HStack(spacing: 100) {
            VStack(alignment: .leading, spacing: 28) {
                Text("Set up from your phone")
                    .font(.system(size: 72, weight: .bold)).foregroundStyle(gold)
                Text("1. Scan the picture with your phone camera.")
                Text("2. Choose your place.")
                Text("3. Tap send. This screen will change by itself.")
                if offline {
                    Text("No internet right now. Trying again.").foregroundStyle(.orange)
                }
                HStack(spacing: 40) {
                    if canSkip { Button("Use Singapore for now", action: onSkip) }
                    if let onCancel { Button("Back", action: onCancel) }
                }
                .padding(.top, 20)
            }
            .font(.system(size: 42))
            .frame(maxWidth: .infinity, alignment: .leading)

            VStack(spacing: 24) {
                if let wait {
                    Image(decorative: qr(TVPairing.phoneLink(code: wait.code)), scale: 1)
                        .interpolation(.none).resizable().frame(width: 380, height: 380)
                        .padding(24).background(Color.white, in: RoundedRectangle(cornerRadius: 24))
                    Text(wait.code)
                        .font(.system(size: 96, weight: .bold, design: .monospaced))
                        .tracking(8)
                    Text("or open prayertimes.asia/tv and type this code")
                        .font(.system(size: 30)).foregroundStyle(.secondary)
                } else {
                    ProgressView().scaleEffect(2)
                }
            }
            .frame(width: 640)
        }
        .padding(.horizontal, 100).padding(.vertical, 60)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(colors: [Color(red: 0.04, green: 0.09, blue: 0.2), Color(red: 0.02, green: 0.04, blue: 0.1)],
                           startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .task { await loop() }
    }

    /// Ask for a code, then every 4 seconds ask whether the phone has sent the place. A new code when it runs out.
    private func loop() async {
        var current: TVPairing.Wait?
        while !Task.isCancelled {
            if current == nil || Date().timeIntervalSince(current!.startedAt) > TVPairing.codeLife {
                current = await TVPairing.start()
                wait = current
                offline = current == nil
                try? await Task.sleep(nanoseconds: current == nil ? 8_000_000_000 : 4_000_000_000)
                continue
            }
            switch await TVPairing.sync(current!) {
            case .place(let text):
                if let p = TVPairing.decodePlace(text) { onPlace(p); return }
                current = nil
            case .gone: current = nil
            case .offline: offline = true
            case .waiting: offline = false
            }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
        }
    }

    private func qr(_ text: String) -> CGImage {
        let f = CIFilter.qrCodeGenerator()
        f.message = Data(text.utf8); f.correctionLevel = "M"
        let ci = f.outputImage!.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
        return CIContext().createCGImage(ci, from: ci.extent)!
    }
}
