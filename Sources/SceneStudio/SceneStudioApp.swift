import SwiftUI

@main
struct SceneStudioApp: App {
    var body: some Scene {
        Window("商品场景图", id: "main") {
            Text("商品场景图")
                .font(.largeTitle.bold())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .defaultSize(width: 720, height: 480)
    }
}
