import BattleCore
import SpriteKit
import SwiftUI

struct BattleView: View {
  @State private var model: MatchModel
  @State private var scene: BattleScene

  init() {
    let model = MatchModel()
    _model = State(initialValue: model)
    _scene = State(initialValue: BattleScene(model: model))
  }

  var body: some View {
    VStack(spacing: 16) {
      // The panels must stay above their robots, so this row does not flip for Arabic.
      HStack(spacing: 24) {
        RobotPanel(fighter: model.battle.left, wins: model.match.wins(.left), side: .left)
        RobotPanel(fighter: model.battle.right, wins: model.match.wins(.right), side: .right)
      }
      .environment(\.layoutDirection, .leftToRight)

      SpriteView(scene: scene)
        .aspectRatio(Battle.arena.x / Battle.arena.y, contentMode: .fit)
        .overlay { PhaseOverlay(model: model) }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .padding()
    .background(Color.black)
  }
}

/// Name, health, rounds won, and what the robot is thinking right now.
private struct RobotPanel: View {
  let fighter: Fighter
  let wins: Int
  let side: Side

  var body: some View {
    VStack(alignment: side == .left ? .leading : .trailing, spacing: 8) {
      HStack(spacing: 14) {
        if side == .right { stars }
        Text(fighter.blueprint.name)
          .font(.title.bold())
          .foregroundStyle(side.color)
        if side == .left { stars }
      }
      GeometryReader { space in
        ZStack(alignment: side == .left ? .leading : .trailing) {
          Capsule().fill(.white.opacity(0.15))
          Capsule().fill(side.color)
            .frame(width: space.size.width * fighter.healthFraction)
        }
      }
      .frame(height: 18)
      Text("\(Int(fighter.health.rounded(.up))) · \(fighter.tactic.title)")
        .font(.headline)
        .foregroundStyle(.secondary)
        .environment(\.layoutDirection, .rightToLeft)
    }
    .frame(maxWidth: .infinity)
    .accessibilityElement(children: .combine)
  }

  private var stars: some View {
    HStack(spacing: 4) {
      ForEach(0..<Match.winsNeeded, id: \.self) { index in
        Image(systemName: index < wins ? "star.fill" : "star")
          .foregroundStyle(.yellow)
      }
    }
    .accessibilityElement()
    .accessibilityLabel("الجولات: \(wins)")
  }
}

/// The big message in the middle: countdown, round result, or match winner.
private struct PhaseOverlay: View {
  let model: MatchModel

  var body: some View {
    switch model.phase {
    case .countdown(let secondsLeft):
      message("\(Int(secondsLeft.rounded(.up)))", color: .white)
    case .fighting:
      EmptyView()
    case .roundOver(.draw, _):
      message("تعادل", color: .white)
    case .roundOver(.won(let side), _):
      message("الجولة لـ«\(name(side))»", color: side.color)
    case .matchOver(let side):
      VStack(spacing: 28) {
        message("فاز «\(name(side))»!", color: side.color)
        Button("مباراة جديدة", systemImage: "arrow.clockwise") { model.restart() }
          .font(.title2.bold())
          .buttonStyle(.borderedProminent)
          .controlSize(.extraLarge)
      }
    }
  }

  private func name(_ side: Side) -> String { model.battle[side].blueprint.name }

  private func message(_ text: String, color: Color) -> some View {
    Text(text)
      .font(.system(size: 76, weight: .black, design: .rounded))
      .foregroundStyle(color)
      .shadow(color: .black, radius: 12)
  }
}

extension Side {
  var color: Color { self == .left ? .cyan : .red }
}

extension Tactic {
  fileprivate var title: String {
    switch self {
    case .charge: "يهجم"
    case .weave: "يراوغ"
    case .retreat: "ينسحب"
    case .orbit: "يحوم"
    }
  }
}
