import BattleCore
import RealityKit
import SwiftUI

struct BattleView: View {
  let model: MatchModel
  let onChangeRobots: () -> Void

  @State private var stage: BattleStage
  @State private var updates: EventSubscription?

  init(model: MatchModel, onChangeRobots: @escaping () -> Void) {
    self.model = model
    self.onChangeRobots = onChangeRobots
    _stage = State(initialValue: BattleStage(model: model))
  }

  var body: some View {
    RealityView { content in
      content.camera = .virtual
      content.renderingEffects.antialiasing = .multisample4X
      if let sky = await World.sky() { content.environment = .skybox(sky) }
      // The player may have left this screen while the sky was loading.
      guard !Task.isCancelled else { return }
      content.add(stage.root)
      updates = content.subscribe(to: SceneEvents.Update.self) { [stage] event in
        stage.update(seconds: event.deltaTime)
      }
    }
    .onGeometryChange(for: CGSize.self, of: \.size) { size in
      if size.height > 0 { stage.aspect = Float(size.width / size.height) }
    }
    .ignoresSafeArea()
    .overlay(alignment: .top) { Panels(model: model) }
    .overlay { PhaseOverlay(model: model, onChangeRobots: onChangeRobots) }
    .onDisappear { updates?.cancel() }
  }
}

/// Its own view, so that the 3D view is not checked again each time the health changes.
private struct Panels: View {
  let model: MatchModel

  var body: some View {
    // The panels must stay on their robots' sides, so this row does not flip for Arabic.
    HStack(spacing: 24) {
      RobotPanel(fighter: model.battle.left, wins: model.match.wins(.left), side: .left)
      RobotPanel(fighter: model.battle.right, wins: model.match.wins(.right), side: .right)
    }
    .environment(\.layoutDirection, .leftToRight)
    .padding()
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
          .font(.title2.bold())
        if side == .left { stars }
      }
      GeometryReader { space in
        ZStack(alignment: side == .left ? .leading : .trailing) {
          Capsule().fill(.white.opacity(0.2))
          Capsule().fill(side.color.gradient)
            .frame(width: space.size.width * fighter.healthFraction)
        }
      }
      .frame(height: 18)
      Text("\(Int(fighter.health.rounded(.up))) · \(fighter.tactic.title)")
        .font(.headline)
        .environment(\.layoutDirection, .rightToLeft)
    }
    .foregroundStyle(.white)
    .padding()
    .frame(maxWidth: .infinity)
    .background(.black.opacity(0.45), in: .rect(cornerRadius: 20))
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

/// The big message in the middle: countdown, round result, or match result.
private struct PhaseOverlay: View {
  let model: MatchModel
  let onChangeRobots: () -> Void

  var body: some View {
    switch model.phase {
    case .countdown(let secondsLeft):
      message("\(Int(secondsLeft.rounded(.up)))", color: .white)
    case .fighting:
      EmptyView()
    case .roundOver(.draw, _):
      message("تعادل", color: .white)
    case .roundOver(.won(let side), _):
      message("\(name(side)) كسب الجولة", color: side.color)
    case .matchOver(let result):
      VStack(spacing: 28) {
        switch result {
        case .won(let side): message("فاز \(name(side))!", color: side.color)
        case .draw: message("المباراة تعادل", color: .white)
        }
        HStack(spacing: 20) {
          Button("غيّروا الآليين", systemImage: "wrench.and.screwdriver", action: onChangeRobots)
            .buttonStyle(.borderedProminent)
          Button("إعادة", systemImage: "arrow.clockwise") { model.restart() }
            .buttonStyle(.bordered)
        }
        .font(.title2.bold())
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
      .multilineTextAlignment(.center)
      .minimumScaleFactor(0.5)
      .padding(.horizontal, 32)
  }
}
