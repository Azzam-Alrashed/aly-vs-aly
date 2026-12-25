import Foundation

public enum Side: Int, CaseIterable, Sendable {
  case left, right

  public var opponent: Side { self == .left ? .right : .left }
}

public struct Fighter: Sendable {
  public let blueprint: Blueprint
  public internal(set) var position: Vector
  public internal(set) var velocity = Vector.zero
  /// Where the robot faces, in radians.
  public internal(set) var heading: Double
  public internal(set) var health: Double
  public internal(set) var tactic: Tactic
  /// Seconds the gadget stays on. Zero when it is off.
  public internal(set) var gadgetTimeLeft = 0.0

  var gadgetCooldown = 0.0
  var weaponCooldown: Double
  /// 1 or -1: which way the robot circles and weaves.
  var turnDirection: Double
  var turnTimeLeft = 0.0

  public var healthFraction: Double { health / blueprint.legs.maxHealth }
  public var isGadgetOn: Bool { gadgetTimeLeft > 0 }

  func isUsing(_ gadget: Gadget) -> Bool { blueprint.gadget == gadget && isGadgetOn }
}

public struct Rocket: Identifiable, Sendable {
  public let id: Int
  public let owner: Side
  public internal(set) var position: Vector
  public let velocity: Vector
}

/// Things the screen may want to show. The battle itself never reads them.
public enum BattleEvent: Equatable, Sendable {
  case rocketFired(at: Vector)
  case rocketExploded(at: Vector)
  case sawHit(at: Vector)
  case gadgetOn(Side)
  case destroyed(Side)
}

public enum Outcome: Equatable, Sendable {
  case won(Side)
  case draw
}

/// One round. Call `step()` once per tick until `outcome` is set.
public struct Battle: Sendable {
  public static let arena = Vector(x: 1000, y: 700)
  public static let tick = 1.0 / 60
  /// After this many seconds, the robot with more of its health left wins.
  public static let timeLimit = 60.0

  static let rocketSpeed = 420.0
  static let rocketRadius = 8.0
  static let sawReach = 14.0
  /// How fast a saw hit throws both robots apart, so that they never grind in a corner.
  static let sawBounce = 620.0
  static let shieldedDamage = 0.25
  static let boostedSpeed = 1.8
  static let orbitDistance = 330.0
  static let wallMargin = 110.0

  public private(set) var left: Fighter
  public private(set) var right: Fighter
  public private(set) var rockets: [Rocket] = []
  public private(set) var elapsed = 0.0
  public private(set) var outcome: Outcome?

  private var random: SeededGenerator
  private var nextRocketID = 0

  public init(left: Blueprint, right: Blueprint, seed: UInt64) {
    var random = SeededGenerator(seed: seed)
    self.left = Self.makeFighter(left, side: .left, random: &random)
    self.right = Self.makeFighter(right, side: .right, random: &random)
    self.random = random
  }

  public internal(set) subscript(side: Side) -> Fighter {
    get { side == .left ? left : right }
    set {
      if side == .left { left = newValue } else { right = newValue }
    }
  }

  /// Advances the battle by one tick and reports what happened.
  public mutating func step() -> [BattleEvent] {
    guard outcome == nil else { return [] }
    var events: [BattleEvent] = []
    elapsed += Self.tick

    // Both robots decide before either moves, so neither side gets an advantage.
    let before = self
    for side in Side.allCases {
      runTimers(side)
      think(side, enemy: before[side.opponent], events: &events)
      move(side, enemy: before[side.opponent])
    }
    separateRobots()

    // Damage is added up first and applied together, so both robots can fall in the same tick.
    var damage: [Side: Double] = [:]
    var recoils: [Side: Vector] = [:]
    var knocks: [Side: Vector] = [:]
    for side in Side.allCases {
      attack(side, damage: &damage, recoils: &recoils, knocks: &knocks, events: &events)
    }
    // Being hit moves a robot more than hitting does.
    for side in Side.allCases {
      if let push = knocks[side] ?? recoils[side] { self[side].velocity = push }
    }
    moveRockets(damage: &damage, events: &events)
    for (side, amount) in damage.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
      hurt(side, by: amount, events: &events)
    }

    finishIfOver(events: &events)
    return events
  }

  // MARK: - Setup

  private static func makeFighter(
    _ blueprint: Blueprint, side: Side, random: inout SeededGenerator
  ) -> Fighter {
    Fighter(
      blueprint: blueprint,
      position: Vector(
        x: side == .left ? 160 : arena.x - 160,
        y: Double.random(in: 200...(arena.y - 200), using: &random)),
      heading: side == .left ? 0 : .pi,
      health: blueprint.legs.maxHealth,
      tactic: blueprint.brain.otherwise,
      weaponCooldown: blueprint.weapon.cooldown,
      turnDirection: Bool.random(using: &random) ? 1 : -1)
  }

  // MARK: - Thinking and moving

  private mutating func runTimers(_ side: Side) {
    self[side].weaponCooldown -= Self.tick
    self[side].gadgetCooldown -= Self.tick
    self[side].gadgetTimeLeft = max(0, self[side].gadgetTimeLeft - Self.tick)
    self[side].turnTimeLeft -= Self.tick
    if self[side].turnTimeLeft <= 0 {
      self[side].turnDirection *= -1
      self[side].turnTimeLeft = Double.random(in: 0.6...1.6, using: &random)
    }
  }

  private mutating func think(_ side: Side, enemy: Fighter, events: inout [BattleEvent]) {
    let me = self[side]
    self[side].tactic = me.blueprint.brain.decide(
      health: me.healthFraction,
      enemyDistance: (enemy.position - me.position).length)
    switch self[side].tactic {
    case .charge, .retreat: useGadget(.boost, side, events: &events)
    case .weave, .orbit: break
    }
  }

  private mutating func move(_ side: Side, enemy: Fighter) {
    var me = self[side]
    let toEnemy = enemy.position - me.position
    let ahead = toEnemy.normalized
    let sideways = ahead.perpendicular * me.turnDirection

    var direction: Vector
    switch me.tactic {
    case .charge: direction = ahead
    case .weave: direction = ahead + sideways * 0.9
    case .retreat: direction = ahead * -1 + sideways * 0.5
    case .orbit:
      // Positive when too far away, negative when too close.
      let correction = (toEnemy.length - Self.orbitDistance) / 100
      direction = sideways + ahead * min(1, max(-1, correction))
    }
    direction = (direction.normalized + wallPush(at: me.position) * 1.4).normalized

    let boost = me.isUsing(.boost) ? Self.boostedSpeed : 1
    let wanted = direction * (me.blueprint.legs.speed * boost)
    // Closing a part of the gap each tick makes the robot feel heavy.
    me.velocity = me.velocity + (wanted - me.velocity) * 0.12
    me.position = clampedToArena(
      me.position + me.velocity * Self.tick, radius: me.blueprint.legs.radius)
    me.heading = ahead.angle
    self[side] = me
  }

  /// Points away from nearby walls, and grows as they get closer.
  private func wallPush(at p: Vector) -> Vector {
    func push(_ distance: Double) -> Double { max(0, 1 - distance / Self.wallMargin) }
    return Vector(
      x: push(p.x) - push(Self.arena.x - p.x),
      y: push(p.y) - push(Self.arena.y - p.y))
  }

  private func clampedToArena(_ p: Vector, radius: Double) -> Vector {
    Vector(
      x: min(Self.arena.x - radius, max(radius, p.x)),
      y: min(Self.arena.y - radius, max(radius, p.y)))
  }

  private mutating func separateRobots() {
    let gap = right.position - left.position
    let overlap = left.blueprint.legs.radius + right.blueprint.legs.radius - gap.length
    guard overlap > 0 else { return }
    let direction = gap == .zero ? Vector(x: 1, y: 0) : gap.normalized
    left.position = clampedToArena(
      left.position - direction * (overlap / 2), radius: left.blueprint.legs.radius)
    right.position = clampedToArena(
      right.position + direction * (overlap / 2), radius: right.blueprint.legs.radius)
  }

  // MARK: - Fighting

  private mutating func attack(
    _ side: Side, damage: inout [Side: Double], recoils: inout [Side: Vector],
    knocks: inout [Side: Vector], events: inout [BattleEvent]
  ) {
    let me = self[side]
    let enemy = self[side.opponent]
    guard me.weaponCooldown <= 0 else { return }
    let toEnemy = enemy.position - me.position

    switch me.blueprint.weapon {
    case .rocket:
      let aimError = Double.random(in: -0.08...0.08, using: &random)
      let aim = Vector(angle: toEnemy.angle + aimError)
      let muzzle = me.position + aim * me.blueprint.legs.radius
      rockets.append(
        Rocket(
          id: nextRocketID, owner: side, position: muzzle, velocity: aim * Self.rocketSpeed))
      nextRocketID += 1
      events.append(.rocketFired(at: muzzle))
    case .saw:
      let reach = me.blueprint.legs.radius + enemy.blueprint.legs.radius + Self.sawReach
      guard toEnemy.length <= reach else { return }
      damage[side.opponent, default: 0] += me.blueprint.weapon.damage
      let edge = toEnemy.normalized * enemy.blueprint.legs.radius
      events.append(.sawHit(at: enemy.position - edge))
      let push = toEnemy.normalized * Self.sawBounce
      recoils[side] = push * -1
      // The robot that was hit also slides sideways, which lets it out of a corner.
      knocks[side.opponent] = push + push.perpendicular * enemy.turnDirection
    }
    // A little uneven, so that two saws do not trade every hit at the same moment and always draw.
    self[side].weaponCooldown =
      me.blueprint.weapon.cooldown * Double.random(in: 0.8...1.2, using: &random)
  }

  private mutating func moveRockets(damage: inout [Side: Double], events: inout [BattleEvent]) {
    var flying: [Rocket] = []
    for var rocket in rockets {
      rocket.position = rocket.position + rocket.velocity * Self.tick
      let target = self[rocket.owner.opponent]
      let hitDistance = target.blueprint.legs.radius + Self.rocketRadius
      let p = rocket.position
      if (target.position - p).length <= hitDistance {
        damage[rocket.owner.opponent, default: 0] += Weapon.rocket.damage
        events.append(.rocketExploded(at: p))
      } else if p.x < 0 || p.y < 0 || p.x > Self.arena.x || p.y > Self.arena.y {
        events.append(.rocketExploded(at: p))
      } else {
        flying.append(rocket)
      }
    }
    rockets = flying
  }

  private mutating func hurt(_ side: Side, by amount: Double, events: inout [BattleEvent]) {
    let factor = self[side].isUsing(.shield) ? Self.shieldedDamage : 1
    self[side].health = max(0, self[side].health - amount * factor)
    // The hit that wakes the shield still does full damage.
    useGadget(.shield, side, events: &events)
  }

  private mutating func useGadget(
    _ gadget: Gadget, _ side: Side, events: inout [BattleEvent]
  ) {
    guard self[side].blueprint.gadget == gadget, self[side].gadgetCooldown <= 0,
      self[side].health > 0
    else { return }
    self[side].gadgetTimeLeft = gadget.duration
    self[side].gadgetCooldown = gadget.cooldown
    events.append(.gadgetOn(side))
  }

  private mutating func finishIfOver(events: inout [BattleEvent]) {
    let fallen = Side.allCases.filter { self[$0].health <= 0 }
    events += fallen.map { .destroyed($0) }
    if fallen.count == 2 {
      outcome = .draw
    } else if let loser = fallen.first {
      outcome = .won(loser.opponent)
    } else if elapsed >= Self.timeLimit {
      let difference = left.healthFraction - right.healthFraction
      outcome = difference == 0 ? .draw : .won(difference > 0 ? .left : .right)
    }
  }
}
