import SwiftUI

struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var settings = APISettings()
    @State private var errorMessage: String?
    @State private var loaded = false
    @FocusState private var focus: Field?
    private enum Field { case address, key }
    private let store = CredentialStore.dify

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("设置").font(.system(size: 18, weight: .semibold))
            VStack(alignment: .leading, spacing: 16) {
                FieldGroup(title: "API 地址") {
                    TextField("API 地址", text: $settings.address)
                        .focused($focus, equals: .address)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .surfaceBox(stroke: focus == .address ? .secondaryInk : .outline)
                }
                FieldGroup(title: "API 密钥") {
                    SecureField("粘贴 Chatflow 应用的 API 密钥", text: $settings.key)
                        .focused($focus, equals: .key)
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .surfaceBox(stroke: focus == .key ? .secondaryInk : .outline)
                }
                Label("地址和密钥仅保存在 Mac 钥匙串中", systemImage: "lock")
                    .font(.system(size: 13))
                    .foregroundStyle(Color.secondaryInk)
            }
            .textFieldStyle(.plain)
            .disableAutocorrection(true)
            .disabled(!loaded)
            if let errorMessage {
                Text(errorMessage).foregroundStyle(Color.danger)
            }
            HStack(spacing: 8) {
                Spacer()
                Button { dismiss() } label: { Text("取消").frame(width: 72) }
                    .buttonStyle(StudioButton())
                    .keyboardShortcut(.cancelAction)
                Button(action: save) { Text("保存").frame(width: 72) }
                    .buttonStyle(StudioButton(primary: true))
                    .keyboardShortcut(.defaultAction)
                    .disabled(!loaded)
            }
        }
        .padding(24)
        .frame(width: 448)
        .font(.system(size: 14))
        .foregroundStyle(Color.ink)
        .background(Color.surface)
        .onAppear {
            do {
                settings = try store.load()
                loaded = true
            } catch {
                errorMessage = "无法读取钥匙串，请检查访问权限后重新打开设置。"
            }
        }
    }

    private func save() {
        settings.address = settings.address.trimmingCharacters(in: .whitespacesAndNewlines)
        settings.key = settings.key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: settings.address),
              let scheme = url.scheme?.lowercased(), ["https", "http"].contains(scheme),
              let host = url.host, !host.isEmpty, url.user == nil, url.password == nil,
              url.query == nil, url.fragment == nil else {
            errorMessage = "请输入有效的 API 地址。"
            focus = .address
            return
        }
        do {
            try store.save(settings)
            dismiss()
        } catch {
            errorMessage = "无法保存到钥匙串，请检查访问权限后重试。"
        }
    }
}
