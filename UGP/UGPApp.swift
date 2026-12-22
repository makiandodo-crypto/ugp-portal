import SwiftUI

@main
struct UGPApp: App {
    @State private var showBoot = true

    var body: some Scene {
        WindowGroup {
            ZStack {
                Color(red: 0.03, green: 0.04, blue: 0.06).ignoresSafeArea()
                if showBoot {
                    BootView {
                        withAnimation(.easeOut(duration: 0.35)) {
                            showBoot = false
                        }
                    }
                } else {
                    ContentView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}

struct BootView: View {
    let onFinish: () -> Void
    @State private var progress: CGFloat = 0
    @State private var status = "INITIALIZING SYSTEM..."

    var body: some View {
        VStack(spacing: 14) {
            Text("UGP")
                .font(.system(size: 64, weight: .black))
                .foregroundStyle(.white)
            Text("UNIVERSAL GAME PORTAL")
                .font(.caption.bold())
                .tracking(3)
                .foregroundStyle(Color.blue.opacity(0.9))

            ProgressView(value: progress)
                .frame(width: 240)
                .tint(.purple)
                .padding(.top, 12)

            Text(status)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .onTapGesture(perform: onFinish)
        .task {
            let steps: [(CGFloat, String)] = [
                (0.35, "LOADING LIBRARY..."),
                (0.72, "MOUNTING COVERS..."),
                (1.00, "SYSTEM READY")
            ]
            for (val, text) in steps {
                try? await Task.sleep(for: .milliseconds(550))
                withAnimation(.easeInOut(duration: 0.35)) {
                    progress = val
                    status = text
                }
            }
            try? await Task.sleep(for: .milliseconds(300))
            onFinish()
        }
    }
}
