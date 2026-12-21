/// Everything a player chooses about a robot: its parts and its brain.
public struct Blueprint: Equatable, Sendable {
  public var name: String
  public var legs: Legs
  public var weapon: Weapon
  public var gadget: Gadget
  /// Nil means the usual orders for the weapon.
  public var customBrain: Brain?

  public var brain: Brain { customBrain ?? weapon.usualBrain }

  public init(
    name: String, legs: Legs = .balanced, weapon: Weapon = .rocket, gadget: Gadget = .shield,
    customBrain: Brain? = nil
  ) {
    self.name = name
    self.legs = legs
    self.weapon = weapon
    self.gadget = gadget
    self.customBrain = customBrain
  }
}

/// Speed costs health: the faster the legs, the less damage the robot can take.
public enum Legs: CaseIterable, Sendable {
  case fast, balanced, strong

  public var maxHealth: Double {
    switch self {
    case .fast: 95
    case .balanced: 120
    case .strong: 150
    }
  }

  /// Arena units per second.
  public var speed: Double {
    switch self {
    case .fast: 230
    case .balanced: 190
    case .strong: 155
    }
  }

  /// The size of the whole robot. A bigger robot is easier to hit.
  public var radius: Double {
    switch self {
    case .fast: 32
    case .balanced: 36
    case .strong: 41
    }
  }
}

public enum Weapon: CaseIterable, Sendable {
  /// Fires from any distance, but flies straight, so a moving robot can dodge it.
  case rocket
  /// Cuts only what it touches, but hits hard and throws both robots apart.
  case saw

  public var damage: Double { self == .rocket ? 14 : 18 }
  /// Seconds between two attacks.
  public var cooldown: Double { self == .rocket ? 1.2 : 0.5 }

  /// Orders that suit the weapon: rockets keep away, saws get close.
  public var usualBrain: Brain {
    switch self {
    case .rocket:
      Brain(rules: [Rule(when: .enemyCloser(than: 220), then: .retreat)], otherwise: .orbit)
    case .saw:
      Brain(rules: [Rule(when: .enemyFarther(than: 260), then: .weave)], otherwise: .charge)
    }
  }
}

public enum Gadget: CaseIterable, Sendable {
  /// Switches on when hit and blocks most of the damage that follows.
  case shield
  /// Switches on when chasing or running away, and gives a short burst of speed.
  case boost

  public var duration: Double { self == .shield ? 1.8 : 0.8 }
  public var cooldown: Double { self == .shield ? 6 : 4 }
}
