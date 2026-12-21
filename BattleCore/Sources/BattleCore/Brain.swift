/// A robot's orders. The first rule whose condition is true decides the tactic.
public struct Brain: Equatable, Sendable {
  public var rules: [Rule]
  public var otherwise: Tactic

  public init(rules: [Rule], otherwise: Tactic) {
    self.rules = rules
    self.otherwise = otherwise
  }

  /// - Parameter health: What is left of the robot's health, from 0 to 1.
  public func decide(health: Double, enemyDistance: Double) -> Tactic {
    let match = rules.first { $0.when.isTrue(health: health, enemyDistance: enemyDistance) }
    return match?.then ?? otherwise
  }
}

public struct Rule: Equatable, Sendable {
  public var when: Condition
  public var then: Tactic

  public init(when: Condition, then: Tactic) {
    self.when = when
    self.then = then
  }
}

public enum Condition: Equatable, Sendable {
  /// A fraction of full health, from 0 to 1.
  case healthBelow(Double)
  case enemyCloser(than: Double)
  case enemyFarther(than: Double)

  func isTrue(health: Double, enemyDistance: Double) -> Bool {
    switch self {
    case .healthBelow(let limit): health < limit
    case .enemyCloser(let limit): enemyDistance < limit
    case .enemyFarther(let limit): enemyDistance > limit
    }
  }
}

/// How a robot moves. Weapons fire by themselves whenever they can.
public enum Tactic: Sendable {
  /// Straight at the enemy.
  case charge
  /// Toward the enemy in a zigzag, which dodges rockets.
  case weave
  /// Away from the enemy.
  case retreat
  /// Around the enemy at a middle distance.
  case orbit
}
