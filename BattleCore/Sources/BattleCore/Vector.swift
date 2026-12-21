import Foundation

/// A 2D point or direction in arena units.
public struct Vector: Equatable, Sendable {
  public var x: Double
  public var y: Double

  public static let zero = Vector(x: 0, y: 0)

  public init(x: Double, y: Double) {
    self.x = x
    self.y = y
  }

  public init(angle: Double) {
    self.init(x: cos(angle), y: sin(angle))
  }

  public var length: Double { hypot(x, y) }
  public var angle: Double { atan2(y, x) }

  /// Same direction with length 1. Zero stays zero.
  public var normalized: Vector { length > 0 ? self * (1 / length) : .zero }

  /// Rotated 90 degrees counterclockwise.
  public var perpendicular: Vector { Vector(x: -y, y: x) }

  public static func + (a: Vector, b: Vector) -> Vector { Vector(x: a.x + b.x, y: a.y + b.y) }
  public static func - (a: Vector, b: Vector) -> Vector { Vector(x: a.x - b.x, y: a.y - b.y) }
  public static func * (a: Vector, k: Double) -> Vector { Vector(x: a.x * k, y: a.y * k) }
}
