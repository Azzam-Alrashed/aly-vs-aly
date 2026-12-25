import BattleCore
import RealityKit
import UIKit

/// The 3D battle. All the rules live in BattleCore; this only shows the result.
@MainActor
final class BattleStage {
  let root = Entity()
  /// Width over height of the view. A narrow view needs the camera farther away.
  var aspect: Float = 1.4

  private let model: MatchModel
  private let camera = PerspectiveCamera()
  private let effects = Effects()
  private let rocketModel = World.rocketModel()
  private var robots: [Side: RobotEntity] = [:]
  private var rockets: [Int: Entity] = [:]
  private var shownRound = 0

  private var cameraTarget: SIMD3<Float> = .zero
  private var cameraDistance: Float = 11

  private static let fieldOfView: Float = 45
  private static let rocketHeight: Float = 0.5

  init(model: MatchModel) {
    self.model = model
    camera.camera.fieldOfViewInDegrees = Self.fieldOfView
    root.addChild(camera)
    root.addChild(World.lights())
    root.addChild(effects.root)
    addArena()
  }

  func update(seconds realSeconds: Double) {
    // After the app returns from the background, the gap may be long. Do not skip through it.
    let seconds = min(0.1, realSeconds)
    let events = model.advance(by: seconds)
    if shownRound != model.round { startRound() }
    for side in Side.allCases {
      robots[side]?.show(
        model.battle[side], at: model.position(of: side), isFighting: model.phase == .fighting,
        seconds: Float(seconds))
    }
    showRockets()
    for event in events { show(event) }
    effects.update(seconds: Float(seconds))
    moveCamera(seconds: Float(seconds))
  }

  // MARK: - Camera

  /// Looks down from the side, follows the middle of the fight, and closes in with the robots.
  private func moveCamera(seconds: Float) {
    let left = World.point(model.position(of: .left))
    let right = World.point(model.position(of: .right))
    let middle = (left + right) / 2

    // Wide enough for both robots, with some room around them.
    let halfView = tan(Self.fieldOfView / 2 * .pi / 180) * min(aspect, 1.5)
    let distance = min(16, max(5.5, (length(right - left) + 3) / (2 * halfView) + 0.8))

    // Slow on purpose: a camera that reacts to every hit makes the arena look shaky.
    cameraTarget += (middle * 0.8 - cameraTarget) * min(1, seconds * 1.2)
    cameraDistance += (distance - cameraDistance) * min(1, seconds * 0.7)

    let tilt: Float = 33 * .pi / 180
    let position = cameraTarget + SIMD3(0, sin(tilt), cos(tilt)) * cameraDistance
    camera.look(at: cameraTarget + [0, 0.8, 0], from: position, relativeTo: nil)
  }

  // MARK: - Arena

  private func addArena() {
    let width = Float(Battle.arena.x) * World.scale
    let depth = Float(Battle.arena.y) * World.scale
    let floor = World.metal(UIColor(red: 0.24, green: 0.27, blue: 0.45, alpha: 1), roughness: 0.55)
    root.addChild(
      World.box([width + 0.6, 0.4, depth + 0.6], corner: 0.05, at: [0, -0.2, 0], floor))

    let line = World.glow(UIColor(red: 0.42, green: 0.48, blue: 0.90, alpha: 1))
    for x in stride(from: -width / 2 + 1, to: width / 2, by: 1) {
      root.addChild(World.box([0.025, 0.012, depth], corner: 0, at: [x, 0.004, 0], line))
    }
    for z in stride(from: -depth / 2 + 1, to: depth / 2, by: 1) {
      root.addChild(World.box([width, 0.012, 0.025], corner: 0, at: [0, 0.004, z], line))
    }

    let wall = World.metal(UIColor(white: 0.3, alpha: 1), roughness: 0.4)
    let strip = World.glow(.systemPurple)
    for side: Float in [1, -1] {
      let x = side * (width / 2 + 0.1)
      let z = side * (depth / 2 + 0.1)
      root.addChild(World.box([0.2, 0.35, depth + 0.4], at: [x, 0.17, 0], wall))
      root.addChild(World.box([0.08, 0.05, depth + 0.4], at: [x, 0.36, 0], strip))
      root.addChild(World.box([width + 0.4, 0.35, 0.2], at: [0, 0.17, z], wall))
      root.addChild(World.box([width + 0.4, 0.05, 0.08], at: [0, 0.36, z], strip))
      for other: Float in [1, -1] {
        let corner = SIMD3<Float>(x, 0, other * (depth / 2 + 0.1))
        root.addChild(World.box([0.4, 0.9, 0.4], corner: 0.05, at: corner + [0, 0.45, 0], wall))
        root.addChild(World.ball(0.16, at: corner + [0, 1.0, 0], strip))
      }
    }
  }

  // MARK: - Battle

  private func startRound() {
    shownRound = model.round
    for robot in robots.values { robot.root.removeFromParent() }
    for rocket in rockets.values { rocket.removeFromParent() }
    rockets = [:]
    effects.clear()
    for side in Side.allCases {
      let robot = RobotEntity(blueprint: model.battle[side].blueprint, color: side.uiColor)
      robots[side] = robot
      root.addChild(robot.root)
    }
  }

  private func showRockets() {
    // Rockets still in the air when a round ends are gone with it.
    let flying = model.phase == .fighting ? model.battle.rockets : []
    let ids = Set(flying.map(\.id))
    for (id, entity) in rockets where !ids.contains(id) {
      entity.removeFromParent()
      rockets[id] = nil
    }
    for rocket in flying {
      let entity = rockets[rocket.id] ?? addRocket(rocket)
      entity.position = World.point(model.position(of: rocket), height: Self.rocketHeight)
    }
  }

  private func addRocket(_ rocket: Rocket) -> Entity {
    let entity = rocketModel.clone(recursive: true)
    entity.orientation = World.facing(rocket.velocity.angle)
    rockets[rocket.id] = entity
    root.addChild(entity)
    return entity
  }

  private func show(_ event: BattleEvent) {
    let height = Self.rocketHeight
    switch event {
    case .rocketFired(let point):
      effects.sparks(
        at: World.point(point, height: height), count: 4, color: .systemYellow, speed: 1)
    case .rocketExploded(let point):
      effects.explosion(at: World.point(point, height: height), size: 1)
    case .sawHit(let point):
      effects.sparks(at: World.point(point, height: height), count: 22, color: .systemYellow)
    case .gadgetOn:
      break  // The robot itself shows its gadget.
    case .destroyed(let side):
      robots[side]?.destroy()
      effects.explosion(at: World.point(model.battle[side].position, height: height), size: 2.6)
    }
  }
}
