import SwiftUI

@main
struct AlyVsAlyApp: App {
  var body: some Scene {
    WindowGroup {
      GameView()
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
  }
}
