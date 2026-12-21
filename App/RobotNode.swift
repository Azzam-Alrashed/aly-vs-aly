import BattleCore
import SpriteKit

/// Draws one robot. The parts it shows come from its blueprint.
final class RobotNode: SKNode {
  private let body = SKNode()
  private let gadgetRing: SKShapeNode

  init(blueprint: Blueprint, color: SKColor) {
    let radius = blueprint.chassis.radius
    gadgetRing = SKShapeNode(circleOfRadius: radius + 10)
    super.init()

    // Everything in `body` is drawn facing right, then turned to the robot's heading.
    for y in [-radius * 0.8, radius * 0.8] {
      let track = SKShapeNode(
        rectOf: CGSize(width: radius * 1.9, height: radius * 0.5), cornerRadius: radius * 0.18)
      track.position.y = y
      track.fillColor = SKColor(white: 0.22, alpha: 1)
      track.strokeColor = SKColor(white: 0.4, alpha: 1)
      body.addChild(track)
    }

    switch blueprint.weapon {
    case .rocket:
      let barrel = SKShapeNode(
        rectOf: CGSize(width: radius * 1.1, height: radius * 0.45), cornerRadius: 4)
      barrel.position.x = radius * 0.8
      barrel.fillColor = SKColor(white: 0.75, alpha: 1)
      barrel.strokeColor = .clear
      body.addChild(barrel)
    case .saw:
      let blade = SKShapeNode(path: Self.sawPath(radius: radius * 0.55))
      blade.position.x = radius * 0.95
      blade.fillColor = SKColor(white: 0.85, alpha: 1)
      blade.strokeColor = SKColor(white: 0.5, alpha: 1)
      blade.run(.repeatForever(.rotate(byAngle: -.pi * 2, duration: 0.35)))
      body.addChild(blade)
    }

    let hull = SKShapeNode(
      rectOf: CGSize(width: radius * 1.5, height: radius * 1.3), cornerRadius: radius * 0.3)
    hull.fillColor = color
    hull.strokeColor = .white
    hull.lineWidth = 2
    body.addChild(hull)

    let eye = SKShapeNode(
      rectOf: CGSize(width: radius * 0.2, height: radius * 0.7), cornerRadius: 3)
    eye.position.x = radius * 0.4
    eye.fillColor = .white
    eye.strokeColor = .clear
    eye.glowWidth = 3
    body.addChild(eye)
    addChild(body)

    gadgetRing.lineWidth = 5
    gadgetRing.glowWidth = 5
    gadgetRing.strokeColor = blueprint.gadget == .shield ? .systemTeal : .systemYellow
    gadgetRing.isHidden = true
    addChild(gadgetRing)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("Robots are only made in code") }

  func show(_ fighter: Fighter) {
    position = CGPoint(fighter.position)
    body.zRotation = fighter.heading
    gadgetRing.isHidden = !fighter.isGadgetOn
  }

  private static func sawPath(radius: Double) -> CGPath {
    let path = CGMutablePath()
    let teeth = 10
    for i in 0..<(teeth * 2) {
      let point = Vector(angle: .pi * Double(i) / Double(teeth))
      let corner = CGPoint(point * (i.isMultiple(of: 2) ? radius : radius * 0.75))
      if i == 0 { path.move(to: corner) } else { path.addLine(to: corner) }
    }
    path.closeSubpath()
    return path
  }
}

extension CGPoint {
  init(_ vector: Vector) { self.init(x: vector.x, y: vector.y) }
}
