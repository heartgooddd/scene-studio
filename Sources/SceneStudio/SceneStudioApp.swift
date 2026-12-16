import SwiftUI

@main
struct SceneStudioApp: App {
    var body: some Scene {
        Window("商品场景图", id: "main") {
            StudioView()
                .frame(minWidth: 1100)
                .ignoresSafeArea(.container, edges: .top)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 800)
    }
}

struct StudioView: View {
    @State private var studio = Studio()
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "square.3.layers.3d")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(Color.onAction)
                    .frame(width: 32, height: 32)
                    .surfaceBox(fill: .action, stroke: .clear)
                Text("商品场景图").font(.system(size: 18, weight: .semibold))
                Spacer()
                Button { showSettings = true } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 17))
                        .frame(width: 36)
                }
                .buttonStyle(StudioButton())
                .focusEffectDisabled()
                .accessibilityLabel("设置")
                .help("设置")
                .keyboardShortcut(",", modifiers: .command)
            }
            .padding(.leading, 96)
            .padding(.trailing, 24)
            .frame(height: 64)
            .background(DragRegion())
            Rectangle().fill(Color.outline).frame(height: 1)
            HStack(alignment: .top, spacing: 32) {
                GenerationPanel(studio: studio)
                    .frame(width: 352)
                ResultPanel(phase: studio.phase)
            }
            .padding(24)
        }
        .font(.system(size: 14))
        .foregroundStyle(Color.ink)
        .tint(Color.ink)
        .background(Color.canvas)
        .sheet(isPresented: $showSettings) { SettingsSheet() }
    }
}

// Keep the custom title bar draggable on macOS 14.
private struct DragRegion: NSViewRepresentable {
    final class Region: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            // SwiftUI includes the hidden title bar when deriving the minimum from content.
            DispatchQueue.main.async { [weak self] in
                self?.window?.minSize = NSSize(width: 1100, height: 720)
            }
        }

        override func mouseDown(with event: NSEvent) {
            window?.performDrag(with: event)
        }
    }

    func makeNSView(context: Context) -> Region { Region() }
    func updateNSView(_ view: Region, context: Context) {}
}
