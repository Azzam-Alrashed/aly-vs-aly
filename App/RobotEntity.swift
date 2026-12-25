import BattleCore
import RealityKit
import UIKit

/// A 3D robot. Its look comes from its blueprint, and it is built facing +x.
@MainActor
final class RobotEntity {
  let root = Entity()

  private let body = Entity()
  private var legs: [Entity] = []
  private var blade: Entity?
  /// The part of the gadget that shows only while it is on.
  private let gadgetEffect = Entity()

  private let radius: Float
  private let hipHeight: Float
  private var stride: Float = 0
  private var time: Float = 0
  /// Seconds since the robot was destroyed. Nil while it still works.
  private var fallTime: Float?

  private let dark = World.metal(UIColor(white: 0.18, alpha: 1), roughness: 0.5)
  private let steel = World.metal(UIColor(white: 0.75, alpha: 1), roughness: 0.25)

  init(blueprint: Blueprint, color: UIColor) {
    radius = Float(blueprint.legs.radius) * World.scale
    let look = LegLook(blueprint.legs)
    hipHeight = look.height

    addLegs(look, color: color)
    addBody(color: color)
    switch blueprint.weapon {
    case .rocket: addLauncher(color: color)
    case .saw: addSaw(color: color)
    }
    switch blueprint.gadget {
    case .shield: addShield()
    case .boost: addBooster()
    }
    gadgetEffect.isEnabled = false
    root.addChild(body)
  }

  /// `isFighting` is false between rounds, when the robot stands still.
  func show(_ fighter: Fighter, at position: Vector, isFighting: Bool, seconds: Float) {
    root.position = World.point(position)
    root.orientation = World.facing(fighter.heading)
    gadgetEffect.isEnabled = isFighting && fighter.isGadgetOn && fallTime == nil
    animate(seconds: seconds, speed: isFighting ? Float(fighter.velocity.length) * World.scale : 0)
  }

  /// Moves the legs, saw and body. `speed` is in metres per second.
  func animate(seconds: Float, speed: Float) {
    time += seconds
    if let fallTime {
      fall(after: fallTime + seconds)
      return
    }
    stride += speed * seconds * 7
    let swing = min(1, speed / 1.2)
    for (index, leg) in legs.enumerated() {
      // Diagonal legs move together, like a trotting horse.
      let phase = stride + (index == 0 || index == 3 ? 0 : .pi)
      leg.orientation = simd_quatf(angle: sin(phase) * 0.45 * swing, axis: [0, 0, 1])
      leg.position.y = hipHeight + max(0, cos(phase)) * 0.07 * swing
    }
    body.position.y = hipHeight + sin(time * 3) * 0.008 + abs(sin(stride)) * 0.03 * swing
    blade?.orientation *= simd_quatf(angle: -seconds * 22, axis: [0, 0, 1])
  }

  func destroy() { fallTime = 0 }

  /// The legs give way and the body drops and tips over.
  private func fall(after seconds: Float) {
    fallTime = seconds
    let progress = min(1, seconds / 0.45)
    let eased = progress * progress
    body.position.y = hipHeight + (radius * 0.3 - hipHeight) * eased
    body.orientation = simd_quatf(angle: 0.55 * eased, axis: normalize([1, 0, 0.4]))
    for (index, leg) in legs.enumerated() {
      leg.position.y = hipHeight * (1 - 0.75 * eased)
      let outward: Float = index % 2 == 0 ? 1 : -1
      leg.orientation = simd_quatf(angle: -outward * 1.1 * eased, axis: [1, 0, 0])
    }
  }

  // MARK: - Parts

  private struct LegLook {
    let height: Float
    let thickness: Float

    init(_ legs: Legs) {
      switch legs {
      case .fast: (height, thickness) = (0.44, 0.028)
      case .balanced: (height, thickness) = (0.36, 0.045)
      case .strong: (height, thickness) = (0.30, 0.075)
      }
    }
  }

  private func addLegs(_ look: LegLook, color: UIColor) {
    for forward: Float in [1, -1] {
      for side: Float in [1, -1] {
        let leg = Entity()
        leg.position = [forward * radius * 0.55, look.height, side * radius * 0.5]
        let knee: SIMD3<Float> = [forward * 0.05, 0.09, side * radius * 0.5]
        let foot: SIMD3<Float> = [forward * 0.1, -look.height + 0.03, side * radius * 0.75]
        let t = look.thickness
        leg.addChild(World.bar(from: .zero, to: knee, radius: t * 1.2, dark))
        leg.addChild(World.bar(from: knee, to: foot, radius: t, steel))
        leg.addChild(World.ball(t * 1.6, at: knee, World.paint(color)))
        leg.addChild(World.box([t * 4.5, 0.05, t * 3.5], at: foot, dark))
        root.addChild(leg)
        legs.append(leg)
      }
    }
  }

  private func addBody(color: UIColor) {
    let r = radius
    body.addChild(World.box([r * 1.6, r * 0.35, r * 1.15], corner: 0.05, dark))
    body.addChild(
      World.box(
        [r * 1.45, r * 0.6, r * 1.25], corner: 0.09, at: [0, r * 0.4, 0], World.paint(color)))
    // Head, with one wide shining eye.
    body.addChild(
      World.box([r * 0.65, r * 0.42, r * 0.75], corner: 0.05, at: [r * 0.3, r * 0.9, 0], steel))
    body.addChild(
      World.box(
        [0.03, r * 0.14, r * 0.55], corner: 0.01, at: [r * 0.63, r * 0.93, 0],
        World.glow(.white)))
    body.addChild(
      World.bar(
        from: [r * 0.1, r * 1.1, -r * 0.25], to: [0, r * 1.6, -r * 0.3], radius: 0.01, steel))
    body.addChild(World.ball(0.03, at: [0, r * 1.6, -r * 0.3], World.glow(color)))
  }

  private func addLauncher(color: UIColor) {
    let r = radius
    for side: Float in [1, -1] {
      let z = side * r * 0.85
      body.addChild(
        World.box([r * 0.9, r * 0.45, r * 0.42], corner: 0.03, at: [0, r * 0.8, z], dark))
      for y in [r * 0.7, r * 0.9] {
        body.addChild(
          World.bar(from: [0, y, z], to: [r * 0.62, y, z], radius: r * 0.09, steel))
        body.addChild(
          World.bar(
            from: [r * 0.6, y, z], to: [r * 0.63, y, z], radius: r * 0.065,
            World.glow(.systemOrange)))
      }
    }
  }

  private func addSaw(color: UIColor) {
    let r = radius
    let center: SIMD3<Float> = [r * 1.25, r * 0.25, 0]
    for side: Float in [1, -1] {
      body.addChild(
        World.bar(
          from: [r * 0.4, r * 0.3, side * r * 0.3], to: center + [0, 0, side * r * 0.12],
          radius: 0.035, dark))
    }
    let blade = Entity()
    blade.position = center
    let size = r * 0.62
    blade.addChild(World.bar(from: [0, 0, -0.015], to: [0, 0, 0.015], radius: size, steel))
    blade.addChild(
      World.bar(from: [0, 0, -0.03], to: [0, 0, 0.03], radius: size * 0.3, World.paint(color)))
    for index in 0..<12 {
      let angle = Float(index) / 12 * 2 * .pi
      let tooth = World.box(
        [size * 0.3, size * 0.3, 0.025], corner: 0, at: [cos(angle) * size, sin(angle) * size, 0],
        steel)
      tooth.orientation = simd_quatf(angle: angle + .pi / 4, axis: [0, 0, 1])
      blade.addChild(tooth)
    }
    body.addChild(blade)
    self.blade = blade
  }

  private func addShield() {
    let r = radius
    body.addChild(
      World.bar(
        from: [-r * 0.45, r * 0.7, 0], to: [-r * 0.45, r * 0.95, 0], radius: r * 0.25, steel))
    body.addChild(World.ball(r * 0.2, at: [-r * 0.45, r * 1.0, 0], World.glow(.cyan)))
    gadgetEffect.addChild(
      World.ball(r * 1.75, at: [0, r * 0.3, 0], World.glow(.cyan, opacity: 0.28)))
    body.addChild(gadgetEffect)
  }

  private func addBooster() {
    let r = radius
    for side: Float in [1, -1] {
      let z = side * r * 0.35
      body.addChild(
        World.bar(
          from: [-r * 0.6, r * 0.45, z], to: [-r * 1.05, r * 0.4, z], radius: r * 0.2, steel))
      let flame = ModelEntity(
        mesh: .generateCone(height: r * 1.3, radius: r * 0.18),
        materials: [World.glow(.systemOrange, opacity: 0.85)])
      flame.position = [-r * 1.7, r * 0.35, z]
      flame.orientation = simd_quatf(from: [0, 1, 0], to: [-1, 0, 0])
      gadgetEffect.addChild(flame)
    }
    body.addChild(gadgetEffect)
  }
}
