import BattleCore
import RealityKit
import SwiftUI

/// The first screen: a robot firing rockets, the name of the game, and one button.
struct CoverView: View {
  let onPlay: () -> Void

  @State private var stage = CoverStage()
  @State private var updates: EventSubscription?

  var body: some View {
    RealityView { content in
      content.camera = .virtual
      content.renderingEffects.antialiasing = .multisample4X
      if let sky = await World.sky() { content.environment = .skybox(sky) }
      // The player may have left this screen while the sky was loading.
      guard !Task.isCancelled else { return }
      content.add(stage.root)
      updates = content.subscribe(to: SceneEvents.Update.self) { [stage] event in
        stage.update(seconds: Float(event.deltaTime))
      }
    }
    .onGeometryChange(for: CGSize.self, of: \.size) { size in
      if size.height > 0 { stage.placeCamera(aspect: Float(size.width / size.height)) }
    }
    .accessibilityHidden(true)
    .ignoresSafeArea()
    .overlay {
      VStack {
        Text("آلي ضد آلي")
          .font(.system(size: 110, weight: .black, design: .rounded))
          .foregroundStyle(.white)
          .shadow(color: .black.opacity(0.6), radius: 14, y: 6)
          .minimumScaleFactor(0.5)
          .lineLimit(1)
        Spacer()
        Button(action: onPlay) {
          Label("العب", systemImage: "play.fill").padding(.horizontal, 60)
        }
        .font(.largeTitle.bold())
        .buttonStyle(.borderedProminent)
        .controlSize(.extraLarge)
        .tint(.orange)
      }
      .padding(48)
    }
    .onDisappear { updates?.cancel() }
  }
}

/// One robot that keeps firing past the camera.
@MainActor
private final class CoverStage {
  let root = Entity()

  private let robot = RobotEntity(
    blueprint: Blueprint(name: "", legs: .balanced, weapon: .rocket, gadget: .shield),
    color: Side.left.uiColor)
  private let camera = PerspectiveCamera()
  private let effects = Effects()
  private let rocketModel = World.rocketModel()
  private var rockets: [Entity] = []
  private var timeToNextShot: Float = 0.4
  private var firesLeft = true

  private static let speed: Float = 3.2
  private static let lifetime: Float = 1.6

  init() {
    camera.camera.fieldOfViewInDegrees = 42
    placeCamera(aspect: 1.4)
    root.addChild(camera)
    root.addChild(World.lights())
    let floor = World.metal(UIColor(red: 0.24, green: 0.27, blue: 0.45, alpha: 1), roughness: 0.55)
    root.addChild(World.box([30, 0.1, 30], corner: 0, at: [0, -0.05, 0], floor))
    root.addChild(robot.root)
    root.addChild(effects.root)
  }

  /// Low and in front, so that the robot looks big and shows its face.
  /// A tall, narrow screen needs the camera farther away.
  func placeCamera(aspect: Float) {
    let direction = normalize(SIMD3<Float>(1.55, 0.42, 1.25))
    let target: SIMD3<Float> = [0.12, 0.42, 0]
    camera.look(at: target, from: target + direction * (2.1 / min(1, aspect)), relativeTo: nil)
  }

  func update(seconds: Float) {
    let seconds = min(0.1, seconds)
    robot.animate(seconds: seconds, speed: 0)
    effects.update(seconds: seconds)

    for rocket in rockets { rocket.position.x += Self.speed * seconds }
    for rocket in rockets where rocket.position.x > Self.speed * Self.lifetime {
      rocket.removeFromParent()
    }
    rockets.removeAll { $0.parent == nil }

    timeToNextShot -= seconds
    if timeToNextShot <= 0 {
      timeToNextShot = 0.7
      fire()
    }
  }

  /// Fires from the two launchers in turn.
  private func fire() {
    let muzzle: SIMD3<Float> = [0.3, 0.65, firesLeft ? 0.31 : -0.31]
    firesLeft.toggle()
    let rocket = rocketModel.clone(recursive: true)
    rocket.position = muzzle
    root.addChild(rocket)
    rockets.append(rocket)
    effects.explosion(at: muzzle, size: 0.4)
    effects.sparks(at: muzzle, count: 14, color: .systemYellow, speed: 1.4)
  }
}
