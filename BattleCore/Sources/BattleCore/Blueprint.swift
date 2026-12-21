/// Everything a player chooses about a robot: its parts and its brain.
public struct Blueprint: Equatable, Sendable {
  public var name: String
  public var chassis: Chassis
  public var weapon: Weapon
  public var gadget: Gadget
  public var brain: Brain

  public init(name: String, chassis: Chassis, weapon: Weapon, gadget: Gadget, brain: Brain) {
    self.name = name
    self.chassis = chassis
    self.weapon = weapon
    self.gadget = gadget
    self.brain = brain
  }
}

public enum Chassis: Sendable {
  case light, heavy

  public var maxHealth: Double { self == .light ? 90 : 150 }
  public var speed: Double { self == .light ? 180 : 165 }
  public var radius: Double { self == .light ? 30 : 42 }
}

public enum Weapon: Sendable {
  /// Fires from any distance, but flies straight, so a moving robot can dodge it.
  case rocket
  /// Cuts only what it touches, but very quickly.
  case saw

  public var damage: Double { self == .rocket ? 14 : 5 }
  /// Seconds between two attacks.
  public var cooldown: Double { self == .rocket ? 1.2 : 0.15 }
}

public enum Gadget: Sendable {
  /// Switches on when hit and blocks most of the damage that follows.
  case shield
  /// Switches on when retreating and gives a short burst of speed.
  case boost

  public var duration: Double { self == .shield ? 1.8 : 0.8 }
  public var cooldown: Double { self == .shield ? 6 : 4 }
}

extension Blueprint {
  /// Fast and fragile: keeps its distance and fires rockets.
  public static let falcon = Blueprint(
    name: "صقر", chassis: .light, weapon: .rocket, gadget: .boost,
    brain: Brain(
      rules: [Rule(when: .enemyCloser(than: 220), then: .retreat)],
      otherwise: .orbit))

  /// Tough and slow: weaves through the rockets, then cuts.
  public static let mountain = Blueprint(
    name: "جبل", chassis: .heavy, weapon: .saw, gadget: .shield,
    brain: Brain(
      rules: [Rule(when: .enemyFarther(than: 260), then: .weave)],
      otherwise: .charge))
}
