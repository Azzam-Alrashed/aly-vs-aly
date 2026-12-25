import BattleCore
import RealityKit
import SwiftUI

/// Shared pieces for building the 3D world. One metre in 3D is 100 arena units.
@MainActor
enum World {
  static let scale: Float = 0.01

  /// The arena is flat, so its `y` becomes depth: larger is farther from the camera.
  static func point(_ p: Vector, height: Float = 0) -> SIMD3<Float> {
    let fromCenter = p - Battle.arena * 0.5
    return [Float(fromCenter.x) * scale, height, -Float(fromCenter.y) * scale]
  }

  static func facing(_ angle: Double) -> simd_quatf {
    simd_quatf(angle: Float(angle), axis: [0, 1, 0])
  }

  // MARK: - Materials

  private struct Look: Hashable {
    enum Kind { case metal, paint, glow }
    let kind: Kind
    let color: UIColor
    let amount: Float
  }

  /// Making a material pauses the drawing, so each one is made once and then used again.
  private static var materials: [Look: RealityKit.Material] = [:]

  private static func material(
    _ look: Look, make: () -> RealityKit.Material
  ) -> RealityKit.Material {
    if let ready = materials[look] { return ready }
    let new = make()
    materials[look] = new
    return new
  }

  static func metal(_ color: UIColor, roughness: Float = 0.35) -> RealityKit.Material {
    material(Look(kind: .metal, color: color, amount: roughness)) {
      var material = PhysicallyBasedMaterial()
      material.baseColor = .init(tint: color)
      material.metallic = 0.7
      material.roughness = .init(floatLiteral: roughness)
      return material
    }
  }

  static func paint(_ color: UIColor) -> RealityKit.Material {
    material(Look(kind: .paint, color: color, amount: 1)) {
      var material = PhysicallyBasedMaterial()
      material.baseColor = .init(tint: color)
      material.metallic = 0.15
      material.roughness = 0.3
      material.clearcoat = 0.8
      return material
    }
  }

  /// A color that ignores the lights, so it looks like it shines.
  static func glow(_ color: UIColor, opacity: Float = 1) -> RealityKit.Material {
    material(Look(kind: .glow, color: color, amount: opacity)) {
      var material = UnlitMaterial(color: color)
      if opacity < 1 { material.blending = .transparent(opacity: .init(floatLiteral: opacity)) }
      return material
    }
  }

  // MARK: - Shapes

  static func box(
    _ size: SIMD3<Float>, corner: Float = 0.02, at position: SIMD3<Float> = .zero,
    _ material: RealityKit.Material
  ) -> ModelEntity {
    let entity = ModelEntity(
      mesh: .generateBox(size: size, cornerRadius: corner), materials: [material])
    entity.position = position
    return entity
  }

  /// A round bar between two points.
  static func bar(
    from start: SIMD3<Float>, to end: SIMD3<Float>, radius: Float, _ material: RealityKit.Material
  ) -> ModelEntity {
    let line = end - start
    let entity = ModelEntity(
      mesh: .generateCylinder(height: length(line), radius: radius), materials: [material])
    entity.position = (start + end) / 2
    entity.orientation = simd_quatf(from: [0, 1, 0], to: normalize(line))
    return entity
  }

  static func ball(
    _ radius: Float, at position: SIMD3<Float> = .zero, _ material: RealityKit.Material
  ) -> ModelEntity {
    let entity = ModelEntity(mesh: .generateSphere(radius: radius), materials: [material])
    entity.position = position
    return entity
  }

  /// Built once, facing +x. Every rocket on the screen is a copy of it.
  static func rocketModel() -> Entity {
    let model = Entity()
    let tip = ModelEntity(
      mesh: .generateCone(height: 0.12, radius: 0.05), materials: [paint(.systemRed)])
    tip.position.x = 0.17
    tip.orientation = simd_quatf(from: [0, 1, 0], to: [1, 0, 0])
    let flame = ModelEntity(
      mesh: .generateCone(height: 0.32, radius: 0.045), materials: [glow(.systemOrange)])
    flame.position.x = -0.27
    flame.orientation = simd_quatf(from: [0, 1, 0], to: [-1, 0, 0])
    model.addChild(
      bar(from: [-0.11, 0, 0], to: [0.11, 0, 0], radius: 0.05, paint(.white)))
    model.addChild(tip)
    model.addChild(flame)
    return model
  }

  // MARK: - Light

  /// A strong warm light with shadows, and a soft blue one that brightens the dark sides.
  static func lights() -> Entity {
    let light = DirectionalLight()
    light.light.intensity = 6500
    light.light.color = UIColor(red: 1, green: 0.95, blue: 0.88, alpha: 1)
    light.shadow = DirectionalLightComponent.Shadow()
    light.look(at: .zero, from: [3, 6, 4], relativeTo: nil)

    let fill = DirectionalLight()
    fill.light.intensity = 3000
    fill.light.color = UIColor(red: 0.65, green: 0.75, blue: 1, alpha: 1)
    fill.look(at: .zero, from: [-4, 3, 5], relativeTo: nil)

    let lights = Entity()
    lights.addChild(light)
    lights.addChild(fill)
    return lights
  }

  /// Slow to make, so every screen shares one.
  private static var readySky: EnvironmentResource?

  /// A night sky with a colored horizon. It is the background and also what metal reflects.
  static func sky() async -> EnvironmentResource? {
    if let readySky { return readySky }
    let size = CGSize(width: 1024, height: 512)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let image = UIGraphicsImageRenderer(size: size, format: format).image { context in
      let colors = [
        UIColor(red: 0.20, green: 0.24, blue: 0.55, alpha: 1),
        UIColor(red: 0.42, green: 0.32, blue: 0.75, alpha: 1),
        UIColor(red: 1.00, green: 0.58, blue: 0.70, alpha: 1),
        UIColor(red: 0.28, green: 0.24, blue: 0.48, alpha: 1),
        UIColor(red: 0.12, green: 0.12, blue: 0.26, alpha: 1),
      ]
      let gradient = CGGradient(
        colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors.map(\.cgColor) as CFArray,
        locations: [0, 0.3, 0.49, 0.53, 1])
      if let gradient {
        context.cgContext.drawLinearGradient(
          gradient, start: .zero, end: CGPoint(x: 0, y: size.height), options: [])
      }
    }
    guard let picture = image.cgImage else { return nil }
    readySky = try? await EnvironmentResource(equirectangular: picture)
    return readySky
  }
}
