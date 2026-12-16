import SwiftUI

struct ResultPanel: View {
    let phase: Phase

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 8) {
                Text("生成结果").font(.system(size: 17, weight: .semibold))
                StatusBadge(phase: phase)
                Spacer()
                if case .complete(let batch) = phase {
                    Text("共 \(batch.images.count) 张")
                        .font(.system(size: 13)).foregroundStyle(Color.secondaryInk)
                }
            }
            .frame(height: 24)
            .padding(.top, 24)
            Rectangle().fill(Color.outline).frame(height: 1)
            switch phase {
            case .waiting:
                emptyState()
            case .failed(let error):
                GeometryReader { geometry in
                    ScrollView {
                        emptyState(error: error)
                            .frame(minHeight: geometry.size.height)
                    }
                }
            case .generating(let ratio, let count, _):
                wall {
                    ForEach(0..<count, id: \.self) { _ in
                        Color.soft.aspectRatio(ratio.value, contentMode: .fit)
                            .overlay { Skeleton() }
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                            .surfaceBox(fill: .clear)
                    }
                }
            case .complete(let batch):
                wall(errors: batch.errors) {
                    ForEach(Array(batch.images.enumerated()), id: \.element.id) { index, item in
                        SceneImageView(item: item, number: index + 1, ratio: batch.ratio)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func emptyState(error: String? = nil) -> some View {
        VStack(spacing: 8) {
            if error != nil {
                Image(systemName: "exclamationmark.circle")
                    .font(.system(size: 32)).foregroundStyle(Color.danger)
                    .padding(.bottom, 8)
            } else {
                ZStack {
                    ForEach([-1, 1], id: \.self) { side in
                        Color.clear.frame(width: 64, height: 56)
                            .surfaceBox(fill: .soft)
                            .rotationEffect(.degrees(Double(side) * 13))
                            .offset(x: CGFloat(side) * 16, y: -8)
                    }
                    Image(systemName: "photo")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color.secondaryInk)
                        .frame(width: 64, height: 56)
                        .surfaceBox(shadow: true)
                }
                .accessibilityHidden(true)
                .padding(.bottom, 16)
            }
            Text(error == nil ? "暂无场景图" : "生成失败")
                .font(.system(size: 16, weight: .semibold))
            Text(error ?? "上传商品图片，点击「生成」后在这里查看结果")
                .foregroundStyle(error == nil ? Color.secondaryInk : .danger)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 24)
        }
        .padding(.bottom, 48)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func wall<Content: View>(errors: [String] = [], @ViewBuilder content: () -> Content) -> some View {
        ScrollView {
            if !errors.isEmpty {
                Text(errors.joined(separator: "\n"))
                    .foregroundStyle(Color.danger)
                    .textSelection(.enabled)
                    .padding(.bottom, 8)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 16), count: 2),
                      spacing: 16, content: content)
        }
    }
}

private struct StatusBadge: View {
    let phase: Phase

    private var symbol: String {
        switch phase {
        case .waiting: "clock"
        case .generating: "hourglass"
        case .complete: "checkmark.circle"
        case .failed: "exclamationmark.circle"
        }
    }

    private var tint: Color {
        if case .failed = phase { return .danger }
        return .ink
    }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: symbol)
            Text(phase.title).lineLimit(1).help(phase.title)
        }
        .font(.system(size: 12, weight: .medium))
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .frame(height: 24)
        .surfaceBox(fill: .soft, stroke: .clear)
    }
}

private struct Skeleton: View {
    @State private var pulse = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Color.secondaryInk.opacity(pulse ? 0.18 : 0.04)
            .onAppear {
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 0.75).repeatForever(autoreverses: true)) {
                        pulse = true
                    }
                }
            }
    }
}
