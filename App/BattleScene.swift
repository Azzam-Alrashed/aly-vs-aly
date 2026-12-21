import BattleCore
import SpriteKit

/// Draws the battle. All the rules live in BattleCore; this only shows the result.
final class BattleScene: SKScene {
  private let model: MatchModel
  /// Holds everything that shakes when a robot is hit.
  private let world = SKNode()
  private var robots: [Side: RobotNode] = [:]
  private var rockets: [Int: SKNode] = [:]
  private var shownRound = 0
  private var lastTime: TimeInterval?

  init(model: MatchModel) {
    self.model = model
    super.init(size: CGSize(width: Battle.arena.x, height: Battle.arena.y))
    scaleMode = .aspectFit
    backgroundColor = SKColor(red: 0.09, green: 0.10, blue: 0.14, alpha: 1)
    addChild(world)
    addFloor()
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("The scene is only made in code") }

  override func update(_ currentTime: TimeInterval) {
    // After the app returns from the background, the gap may be long. Do not skip through it.
    let seconds = min(0.1, currentTime - (lastTime ?? currentTime))
    lastTime = currentTime

    let events = model.advance(by: seconds)
    if shownRound != model.round { startRound() }
    for side in Side.allCases { robots[side]?.show(model.battle[side]) }
    showRockets()
    for event in events { show(event) }
  }

  // MARK: - Drawing

  private func addFloor() {
    let grid = CGMutablePath()
    for x in stride(from: 0, through: size.width, by: 50) {
      grid.move(to: CGPoint(x: x, y: 0))
      grid.addLine(to: CGPoint(x: x, y: size.height))
    }
    for y in stride(from: 0, through: size.height, by: 50) {
      grid.move(to: CGPoint(x: 0, y: y))
      grid.addLine(to: CGPoint(x: size.width, y: y))
    }
    let lines = SKShapeNode(path: grid)
    lines.strokeColor = SKColor(white: 1, alpha: 0.05)
    world.addChild(lines)

    let border = SKShapeNode(
      rect: CGRect(origin: .zero, size: size).insetBy(dx: 3, dy: 3), cornerRadius: 18)
    border.strokeColor = SKColor(white: 1, alpha: 0.35)
    border.lineWidth = 4
    world.addChild(border)
  }

  private func startRound() {
    shownRound = model.round
    for robot in robots.values { robot.removeFromParent() }
    for rocket in rockets.values { rocket.removeFromParent() }
    rockets = [:]
    for side in Side.allCases {
      let robot = RobotNode(
        blueprint: model.battle[side].blueprint, color: SKColor(side.color))
      robots[side] = robot
      world.addChild(robot)
    }
  }

  private func showRockets() {
    let flying = model.battle.rockets
    let ids = Set(flying.map(\.id))
    for (id, node) in rockets where !ids.contains(id) {
      node.removeFromParent()
      rockets[id] = nil
    }
    for rocket in flying {
      let node = rockets[rocket.id] ?? makeRocket(rocket)
      node.position = CGPoint(rocket.position)
    }
  }

  private func makeRocket(_ rocket: Rocket) -> SKNode {
    let node = SKShapeNode(rectOf: CGSize(width: 24, height: 9), cornerRadius: 4.5)
    node.fillColor = .systemOrange
    node.strokeColor = .white
    node.glowWidth = 3
    node.zRotation = rocket.velocity.angle
    rockets[rocket.id] = node
    world.addChild(node)
    return node
  }

  private func show(_ event: BattleEvent) {
    switch event {
    case .rocketFired(let point):
      burst(at: point, color: .systemYellow, count: 4, distance: 25)
    case .rocketExploded(let point):
      burst(at: point, color: .systemOrange, count: 14, distance: 70)
      shake(by: 5)
    case .sawHit(let point):
      burst(at: point, color: .systemYellow, count: 5, distance: 45)
    case .gadgetOn:
      break  // The ring around the robot already shows it.
    case .destroyed(let side):
      burst(at: CGPoint(model.battle[side].position), color: .systemRed, count: 40, distance: 190)
      robots[side]?.run(.group([.fadeOut(withDuration: 0.4), .scale(to: 0.3, duration: 0.4)]))
      shake(by: 16)
    }
  }

  private func burst(at point: Vector, color: SKColor, count: Int, distance: CGFloat) {
    burst(at: CGPoint(point), color: color, count: count, distance: distance)
  }

  private func burst(at point: CGPoint, color: SKColor, count: Int, distance: CGFloat) {
    for _ in 0..<count {
      let spark = SKShapeNode(circleOfRadius: .random(in: 2...5))
      spark.fillColor = color
      spark.strokeColor = .clear
      spark.position = point
      world.addChild(spark)
      let angle = CGFloat.random(in: 0...(2 * .pi))
      let length = distance * .random(in: 0.4...1)
      let fly = SKAction.moveBy(x: cos(angle) * length, y: sin(angle) * length, duration: 0.45)
      fly.timingMode = .easeOut
      spark.run(
        .sequence([.group([fly, .fadeOut(withDuration: 0.45)]), .removeFromParent()]))
    }
  }

  private func shake(by amount: CGFloat) {
    let moves = (0..<4).map { _ in
      SKAction.move(
        to: CGPoint(x: .random(in: -amount...amount), y: .random(in: -amount...amount)),
        duration: 0.04)
    }
    world.run(.sequence(moves + [.move(to: .zero, duration: 0.04)]), withKey: "shake")
  }
}
