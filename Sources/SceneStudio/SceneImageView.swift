import SwiftUI

struct SceneImageView: View {
    let item: SceneImage
    let number: Int
    let ratio: ImageRatio
    @State private var enlarged = false
    @State private var zoomed = false
    @State private var saved: URL?
    @State private var saveError: String?

    var body: some View {
        VStack(spacing: 8) {
            Button { zoomed = false; enlarged = true } label: {
                Color.soft.aspectRatio(ratio.value, contentMode: .fit)
                    .overlay { Image(nsImage: item.image).resizable().scaledToFit() }
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                    .surfaceBox(fill: .clear)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("点击查看大图")
            .accessibilityLabel("查看第 \(number) 张大图")
            HStack {
                Text("场景图 \(number)").foregroundStyle(Color.secondaryInk)
                Spacer()
                saveButton
            }
            errorText
        }
        .sheet(isPresented: $enlarged) {
            let screen = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1100, height: 720)
            VStack(spacing: 16) {
                HStack(spacing: 8) {
                    Text("场景图 \(number)").fontWeight(.semibold)
                    Spacer()
                    Button { zoomed.toggle() } label: {
                        Image(systemName: zoomed ? "minus.magnifyingglass" : "plus.magnifyingglass")
                            .frame(width: 36)
                    }
                    .buttonStyle(StudioButton())
                    .help(zoomed ? "适应窗口" : "放大两倍")
                    saveButton
                    Button { enlarged = false } label: {
                        Image(systemName: "xmark").frame(width: 36)
                    }
                    .buttonStyle(StudioButton())
                    .accessibilityLabel("关闭")
                    .keyboardShortcut(.cancelAction)
                }
                errorText
                GeometryReader { geometry in
                    let size = geometry.size
                    let scale: CGFloat = zoomed ? 2 : 1
                    ScrollView([.horizontal, .vertical]) {
                        Image(nsImage: item.image)
                            .resizable().scaledToFit()
                            .frame(width: size.width * scale, height: size.height * scale)
                    }
                    .defaultScrollAnchor(.center)
                }
            }
            .padding(24)
            .frame(width: min(1200, screen.width * 0.85), height: min(1000, screen.height * 0.82))
            .foregroundStyle(Color.ink)
            .background(Color.canvas)
        }
    }

    private var saveButton: some View {
        Button {
            if let saved {
                NSWorkspace.shared.activateFileViewerSelecting([saved])
                return
            }
            do {
                saved = try item.save()
                saveError = nil
            } catch {
                saveError = error.localizedDescription
            }
        } label: {
            Label(saved == nil ? "保存到下载" : "已保存 · 显示", systemImage: saved == nil ? "arrow.down.to.line" : "checkmark")
                .padding(.horizontal, 12)
        }
        .buttonStyle(StudioButton())
    }

    @ViewBuilder private var errorText: some View {
        if let saveError {
            Text(saveError).foregroundStyle(Color.danger).textSelection(.enabled)
        }
    }
}
