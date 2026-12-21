import SwiftUI

@main
struct AlyVsAlyApp: App {
  var body: some Scene {
    WindowGroup {
      BattleView()
        .preferredColorScheme(.dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
    }
  }
}
