import BattleCore
import RealityKit
import SwiftUI

/// One player picks the parts of their robot and sees it change.
struct BuildView: View {
  @Binding var blueprint: Blueprint
  let side: Side
  let doneTitle: String
  let onDone: () -> Void

  @State private var isWide = true

  var body: some View {
    let layout =
      isWide ? AnyLayout(HStackLayout(spacing: 24)) : AnyLayout(VStackLayout(spacing: 16))
    layout {
      VStack(spacing: 12) {
        Text("\(blueprint.name)، اصنع آليّك")
          .font(.largeTitle.bold())
          .foregroundStyle(side.color)
        RobotPreview(blueprint: blueprint, color: side.uiColor)
          .clipShape(.rect(cornerRadius: 28))
          .accessibilityHidden(true)
        stat("السرعة", blueprint.legs.speed, of: Legs.fast.speed)
        stat("الدم", blueprint.legs.maxHealth, of: Legs.strong.maxHealth)
      }
      VStack(spacing: 16) {
        ScrollView {
          VStack(alignment: .leading, spacing: 14) {
            PartPicker(title: "الرجل", choice: $blueprint.legs)
            PartPicker(title: "السلاح", choice: $blueprint.weapon)
            PartPicker(title: "الإضافة", choice: $blueprint.gadget)
          }
        }
        .scrollBounceBehavior(.basedOnSize)
        Button(action: onDone) {
          Text(doneTitle).frame(maxWidth: .infinity)
        }
        .font(.title2.bold())
        .buttonStyle(.borderedProminent)
        .controlSize(.extraLarge)
        .tint(side.color)
      }
    }
    .padding(24)
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Color(red: 0.07, green: 0.07, blue: 0.13))
    .onGeometryChange(
      for: Bool.self, of: { $0.size.width > $0.size.height }, action: { isWide = $0 })
  }

  private func stat(_ title: String, _ value: Double, of maximum: Double) -> some View {
    HStack {
      Text(title).frame(width: 70, alignment: .leading)
      ProgressView(value: value, total: maximum).tint(side.color)
      Text("\(Int(value))").monospacedDigit().frame(width: 50, alignment: .trailing)
    }
    .font(.headline)
    .animation(.snappy, value: value)
  }
}

/// A row of cards. Exactly one is chosen.
private struct PartPicker<Choice: Part>: View where Choice.AllCases: RandomAccessCollection {
  let title: String
  @Binding var choice: Choice

  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      Text(title).font(.title2.bold())
      HStack(spacing: 12) {
        ForEach(Choice.allCases, id: \.self) { part in
          Button {
            choice = part
          } label: {
            card(part)
          }
          .buttonStyle(.plain)
          .accessibilityAddTraits(part == choice ? .isSelected : [])
        }
      }
    }
  }

  private func card(_ part: Choice) -> some View {
    VStack(spacing: 8) {
      Image(systemName: part.symbol).font(.largeTitle)
      Text(part.title).font(.title3.bold())
      Label(part.strength, systemImage: "plus.circle.fill").foregroundStyle(.green)
      Label(part.weakness, systemImage: "minus.circle.fill").foregroundStyle(.orange)
    }
    .font(.subheadline)
    .multilineTextAlignment(.center)
    .padding(12)
    .frame(maxWidth: .infinity, minHeight: 165)
    .background(.white.opacity(part == choice ? 0.18 : 0.06), in: .rect(cornerRadius: 18))
    .overlay {
      RoundedRectangle(cornerRadius: 18)
        .strokeBorder(part == choice ? Color.white : .clear, lineWidth: 3)
    }
    .contentShape(.rect)
  }
}

/// The robot on a turntable.
private struct RobotPreview: View {
  let blueprint: Blueprint
  let color: UIColor

  @State private var turntable = Turntable()
  @State private var updates: EventSubscription?

  var body: some View {
    RealityView { content in
      content.camera = .virtual
      content.renderingEffects.antialiasing = .multisample4X
      if let sky = await World.sky() { content.environment = .skybox(sky) }
      // The player may have left this screen while the sky was loading.
      guard !Task.isCancelled else { return }
      content.add(turntable.root)
      updates = content.subscribe(to: SceneEvents.Update.self) { [turntable] event in
        turntable.update(seconds: Float(event.deltaTime))
      }
    }
    .onChange(of: blueprint, initial: true) { turntable.show(blueprint, color: color) }
    .onDisappear { updates?.cancel() }
  }
}

@MainActor
private final class Turntable {
  let root = Entity()
  private let table = Entity()
  private var robot: RobotEntity?

  init() {
    let camera = PerspectiveCamera()
    camera.camera.fieldOfViewInDegrees = 40
    camera.look(at: [0, 0.38, 0], from: [0, 1.2, 2.3], relativeTo: nil)
    root.addChild(camera)
    root.addChild(World.lights())
    table.addChild(
      World.bar(
        from: [0, -0.1, 0], to: .zero, radius: 0.85, World.metal(UIColor(white: 0.25, alpha: 1))))
    table.orientation = World.facing(-0.6)
    root.addChild(table)
  }

  func show(_ blueprint: Blueprint, color: UIColor) {
    robot?.root.removeFromParent()
    let robot = RobotEntity(blueprint: blueprint, color: color)
    table.addChild(robot.root)
    self.robot = robot
  }

  func update(seconds: Float) {
    table.orientation *= simd_quatf(angle: seconds * 0.5, axis: [0, 1, 0])
    // Walks on the spot, so the player can see how the legs move.
    robot?.animate(seconds: seconds, speed: 0.9)
  }
}
