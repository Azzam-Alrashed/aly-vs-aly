import BattleCore
import SwiftUI

/// Moves between the screens: the cover, player one builds, player two builds, then the robots fight.
struct GameView: View {
  private enum Screen {
    case cover
    case build(Side)
    case handOver
    case battle(MatchModel)
  }

  @State private var screen = Screen.cover
  @State private var left = Blueprint(name: "اللاعب الأول", legs: .fast, weapon: .rocket)
  @State private var right = Blueprint(name: "اللاعب الثاني", legs: .strong, weapon: .saw)

  var body: some View {
    switch screen {
    case .cover:
      CoverView { screen = .build(.left) }
    case .build(.left):
      BuildView(blueprint: $left, side: .left, doneTitle: "خلصت") { screen = .handOver }
        .id(Side.left)
    case .handOver:
      handOver
    case .build(.right):
      BuildView(blueprint: $right, side: .right, doneTitle: "ابدأ القتال!") {
        screen = .battle(MatchModel(left: left, right: right))
      }
      .id(Side.right)
    case .battle(let model):
      BattleView(model: model) { screen = .build(.left) }
    }
  }

  /// Hides the first robot while the iPad changes hands.
  private var handOver: some View {
    VStack(spacing: 28) {
      Image(systemName: "ipad.landscape").font(.system(size: 110))
      Text("عطه خويك").font(.system(size: 64, weight: .black, design: .rounded))
      Text("لا تعلّمه وش صنعت!").font(.title2).foregroundStyle(.secondary)
      Button("أنا اللاعب الثاني") { screen = .build(.right) }
        .font(.title2.bold())
        .buttonStyle(.borderedProminent)
        .controlSize(.extraLarge)
        .tint(Side.right.color)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(red: 0.07, green: 0.07, blue: 0.13))
  }
}
