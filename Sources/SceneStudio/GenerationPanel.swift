import SwiftUI

struct GenerationPanel: View {
    @Bindable var studio: Studio
    @FocusState private var editing: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("生成设置")
                .font(.system(size: 17, weight: .semibold))
                .frame(height: 24)
            UploadBox(studio: studio)
            FieldGroup(title: "图片尺寸") {
                SelectionMenu(title: "图片尺寸", selection: $studio.ratio) {
                    let ratio = studio.ratio.value
                    RoundedRectangle(cornerRadius: 2)
                        .strokeBorder(Color.secondaryInk, lineWidth: 1.4)
                        .frame(width: 16 * min(1, ratio), height: 16 * min(1, 1 / ratio))
                        .frame(width: 16, height: 16)
                }
            }
            FieldGroup(title: "场景类型") {
                SelectionMenu(title: "场景类型", selection: $studio.scene) {
                    Image(systemName: studio.scene == .both ? "square.grid.2x2" :
                            studio.scene == .product ? "shippingbox" : "hand.tap")
                        .foregroundStyle(Color.secondaryInk)
                        .frame(width: 16)
                }
            }
            FieldGroup(title: "生成数量") {
                HStack(spacing: 8) {
                    ForEach(1...4, id: \.self) { number in
                        Button { studio.count = number } label: {
                            Text("\(number)").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(StudioButton(primary: studio.count == number))
                        .accessibilityLabel("\(number) 张")
                        .accessibilityAddTraits(studio.count == number ? .isSelected : [])
                    }
                }
            }
            FieldGroup(title: "补充要求") {
                TextEditor(text: $studio.notes)
                    .font(.system(size: 14))
                    .scrollContentBackground(.hidden)
                    .focused($editing)
                    .overlay(alignment: .topLeading) {
                        if studio.notes.isEmpty {
                            Text("比如：北欧风、暖色调")
                                .foregroundStyle(Color.secondaryInk)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
                    .accessibilityLabel("补充要求")
                    .padding(8)
                    .frame(minHeight: 64, idealHeight: 96, maxHeight: .infinity)
                    .surfaceBox(stroke: editing ? .secondaryInk : .outline)
            }
            Button {
                editing = false
                Task { await studio.generate() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                    Text(studio.phase.isBusy ? "生成中" : "生成")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(StudioButton(primary: true))
        }
        .disabled(studio.phase.isBusy)
        .padding(24)
        .surfaceBox(shadow: true)
    }
}

private struct SelectionMenu<Value: RawRepresentable & CaseIterable & Hashable, Icon: View>: View
where Value.RawValue == String {
    let title: String
    @Binding var selection: Value
    @ViewBuilder let icon: () -> Icon
    @State private var hovering = false

    var body: some View {
        Menu {
            ForEach(Array(Value.allCases), id: \.self) { option in
                Button { selection = option } label: {
                    if option == selection {
                        Label(option.rawValue, systemImage: "checkmark")
                    } else {
                        Text(option.rawValue)
                    }
                }
            }
        } label: {
            Text(selection.rawValue).frame(maxWidth: .infinity)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
        .contentShape(Rectangle())
        .overlay {
            // macOS flattens Menu labels. Keep the native menu and draw its face separately.
            HStack(spacing: 8) {
                icon()
                Text(selection.rawValue)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.secondaryInk)
            }
            .padding(.horizontal, 16)
            .frame(height: 36)
            .surfaceBox(fill: hovering ? .soft : .surface)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
        .onHover { hovering = $0 }
        .accessibilityLabel(title)
        .accessibilityValue(selection.rawValue)
    }
}

private struct UploadBox: View {
    let studio: Studio
    @State private var targeted = false
    @State private var hovering = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        Button(action: studio.chooseImage) {
            Color.clear
                .frame(minHeight: 112, idealHeight: 160, maxHeight: 200)
                .overlay {
                    if let image = studio.image {
                        Image(nsImage: image)
                            .resizable().scaledToFit().padding(8)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .overlay(alignment: .bottomTrailing) {
                                Label("换一张", systemImage: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 12, weight: .medium))
                                    .fixedSize()
                                    .padding(.horizontal, 8)
                                    .frame(height: 36)
                                    .surfaceBox(shadow: true)
                                    .padding(8)
                            }
                    } else {
                        VStack(spacing: 8) {
                            Image(systemName: "photo.badge.plus")
                                .font(.system(size: 26, weight: .regular))
                                .foregroundStyle(Color.secondaryInk)
                            Text("点击上传商品图片").fontWeight(.medium)
                            Text("或将图片拖到这里")
                                .font(.system(size: 13))
                                .foregroundStyle(Color.secondaryInk)
                        }
                    }
                }
                .background(shape.fill(targeted || hovering ? Color.soft : .canvas))
                .overlay(shape.strokeBorder(targeted ? Color.ink : .secondaryInk.opacity(0.5),
                                             style: StrokeStyle(lineWidth: 1, dash: [5, 4])))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(studio.image == nil ? "上传商品图片" : "换一张")
        .onHover { hovering = $0 }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first, !studio.phase.isBusy else { return false }
            studio.loadImage(url)
            return true
        } isTargeted: { targeted = $0 }
    }
}
