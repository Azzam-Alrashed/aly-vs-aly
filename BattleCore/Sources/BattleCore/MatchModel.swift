import Observation

/// Runs a best-of-three match: countdown, round, short pause, next round.
@MainActor @Observable
public final class MatchModel {
  public enum Phase: Equatable {
    case countdown(secondsLeft: Double)
    case fighting
    case roundOver(Outcome, secondsLeft: Double)
    case matchOver(Outcome)
  }

  public let leftRobot: Blueprint
  public let rightRobot: Blueprint

  public private(set) var match = Match()
  public private(set) var battle: Battle
  public private(set) var phase = Phase.countdown(secondsLeft: countdownLength)
  /// Goes up with every new round, so the scene knows when to rebuild the robots.
  public private(set) var round = 1

  /// The battle one tick ago. See `position(of:)`.
  @ObservationIgnored private var previous: Battle

  private static let countdownLength = 3.0
  private static let pauseLength = 2.5

  /// Real time that has not been turned into battle ticks yet. It starts at half a tick, because
  /// at zero, tiny rounding errors would make some frames run no tick and others two.
  @ObservationIgnored private var unusedTime = Battle.tick / 2

  public init(left: Blueprint, right: Blueprint) {
    leftRobot = left
    rightRobot = right
    let battle = Battle(left: left, right: right, seed: .random(in: 0...UInt64.max))
    self.battle = battle
    previous = battle
  }

  /// Moves the match forward by real time and returns what happened, for the scene to draw.
  public func advance(by seconds: Double) -> [BattleEvent] {
    switch phase {
    case .countdown(let left):
      phase = left > seconds ? .countdown(secondsLeft: left - seconds) : .fighting
      return []
    case .fighting:
      return fight(for: seconds)
    case .roundOver(let outcome, let left):
      if left > seconds {
        phase = .roundOver(outcome, secondsLeft: left - seconds)
      } else if let result = match.result {
        phase = .matchOver(result)
      } else {
        startRound()
      }
      return []
    case .matchOver:
      return []
    }
  }

  public func restart() {
    match = Match()
    startRound()
  }

  /// Where to draw a robot. Frames fall between ticks, so this slides from the last tick to the
  /// newest one instead of jumping.
  public func position(of side: Side) -> Vector {
    slide(from: previous[side].position, to: battle[side].position)
  }

  /// Where to draw a rocket.
  public func position(of rocket: Rocket) -> Vector {
    slide(from: rocket.position - rocket.velocity * Battle.tick, to: rocket.position)
  }

  private func slide(from old: Vector, to new: Vector) -> Vector {
    guard phase == .fighting else { return new }
    return old + (new - old) * min(1, unusedTime / Battle.tick)
  }

  /// The battle always moves in equal ticks, whatever the screen's frame rate is.
  private func fight(for seconds: Double) -> [BattleEvent] {
    unusedTime += seconds
    var events: [BattleEvent] = []
    while unusedTime >= Battle.tick, battle.outcome == nil {
      previous = battle
      events += battle.step()
      unusedTime -= Battle.tick
    }
    if let outcome = battle.outcome {
      match.record(outcome)
      phase = .roundOver(outcome, secondsLeft: Self.pauseLength)
    }
    return events
  }

  private func startRound() {
    battle = Battle(left: leftRobot, right: rightRobot, seed: .random(in: 0...UInt64.max))
    previous = battle
    unusedTime = Battle.tick / 2
    round += 1
    phase = .countdown(secondsLeft: Self.countdownLength)
  }
}
