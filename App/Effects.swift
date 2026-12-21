import RealityKit
import UIKit

/// Short-lived pieces: sparks, fire and smoke.
@MainActor
final class Effects {
  let root = Entity()

  private struct Piece {
    let entity: Entity
    var velocity: SIMD3<Float>
    let gravity: Float
    let startScale: Float
    let endScale: Float
    let lifetime: Float
    var age: Float = 0
  }

  private var pieces: [Piece] = []
  private let cube = MeshResource.generateBox(size: 0.05)
  private let sphere = MeshResource.generateSphere(radius: 0.1)

  func update(seconds: Float) {
    for index in pieces.indices {
      pieces[index].age += seconds
      pieces[index].velocity.y -= pieces[index].gravity * seconds
      let piece = pieces[index]
      piece.entity.position += piece.velocity * seconds
      // Sparks bounce off the floor.
      if piece.entity.position.y < 0.03, piece.velocity.y < 0 {
        piece.entity.position.y = 0.03
        pieces[index].velocity *= [0.6, -0.4, 0.6]
      }
      let progress = min(1, piece.age / piece.lifetime)
      let scale = piece.startScale + (piece.endScale - piece.startScale) * progress
      piece.entity.scale = .init(repeating: max(0.001, scale))
    }
    for piece in pieces where piece.age >= piece.lifetime { piece.entity.removeFromParent() }
    pieces.removeAll { $0.age >= $0.lifetime }
  }

  func clear() {
    for piece in pieces { piece.entity.removeFromParent() }
    pieces = []
  }

  func sparks(at point: SIMD3<Float>, count: Int, color: UIColor, speed: Float = 3) {
    let material = World.glow(color)
    for _ in 0..<count {
      let angle = Float.random(in: 0...(2 * .pi))
      let out = Float.random(in: 0.3...1) * speed
      add(
        cube, material, at: point,
        velocity: [cos(angle) * out, .random(in: 0.5...1.2) * speed, sin(angle) * out],
        gravity: 9, from: .random(in: 0.5...1.2), to: 0, lifetime: .random(in: 0.4...0.9))
    }
  }

  /// `size` 1 is a rocket hit. Larger is a robot blowing up.
  func explosion(at point: SIMD3<Float>, size: Float) {
    add(
      sphere, World.glow(.white, opacity: 0.9), at: point, from: 1 * size, to: 3.2 * size,
      lifetime: 0.1)
    for color in [UIColor.systemOrange, .systemYellow, .systemRed] {
      for _ in 0..<Int(3 * size) {
        add(
          sphere, World.glow(color, opacity: 0.8), at: point, velocity: drift(0.9 * size),
          from: .random(in: 1.2...2) * size, to: 0, lifetime: .random(in: 0.25...0.5))
      }
    }
    for _ in 0..<Int(4 * size) {
      add(
        sphere, World.glow(UIColor(white: 0.25, alpha: 1), opacity: 0.35), at: point,
        velocity: drift(0.5 * size) + [0, 0.8, 0], from: 0.8 * size, to: 2.4 * size,
        lifetime: .random(in: 0.5...0.9))
    }
    sparks(at: point, count: Int(10 * size), color: .systemYellow, speed: 2.5 + size)
  }

  private func drift(_ speed: Float) -> SIMD3<Float> {
    [
      .random(in: -speed...speed), .random(in: 0...speed), .random(in: -speed...speed),
    ]
  }

  private func add(
    _ mesh: MeshResource, _ material: RealityKit.Material, at point: SIMD3<Float>,
    velocity: SIMD3<Float> = .zero, gravity: Float = 0, from startScale: Float,
    to endScale: Float, lifetime: Float
  ) {
    let entity = ModelEntity(mesh: mesh, materials: [material])
    entity.position = point
    entity.scale = .init(repeating: startScale)
    root.addChild(entity)
    pieces.append(
      Piece(
        entity: entity, velocity: velocity, gravity: gravity, startScale: startScale,
        endScale: endScale, lifetime: lifetime))
  }
}
