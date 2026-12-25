import Testing

@testable import BattleCore

/// Runs a whole battle and returns its final state.
private func fight(_ left: Blueprint, _ right: Blueprint, seed: UInt64) -> Battle {
  var battle = Battle(left: left, right: right, seed: seed)
  while battle.outcome == nil { _ = battle.step() }
  return battle
}

private let shooter = Blueprint(name: "shooter", legs: .fast, weapon: .rocket, gadget: .boost)
private let cutter = Blueprint(name: "cutter", legs: .strong, weapon: .saw, gadget: .shield)

private func robot(
  legs: Legs = .strong, weapon: Weapon = .saw, gadget: Gadget = .boost,
  _ tactic: Tactic = .charge
) -> Blueprint {
  Blueprint(
    name: "test", legs: legs, weapon: weapon, gadget: gadget,
    customBrain: Brain(rules: [], otherwise: tactic))
}

@Test func firstMatchingRuleWins() {
  let brain = Brain(
    rules: [
      Rule(when: .healthBelow(0.3), then: .retreat),
      Rule(when: .enemyCloser(than: 100), then: .charge),
      Rule(when: .enemyFarther(than: 500), then: .weave),
    ],
    otherwise: .orbit)
  #expect(brain.decide(health: 0.2, enemyDistance: 50) == .retreat)
  #expect(brain.decide(health: 1, enemyDistance: 50) == .charge)
  #expect(brain.decide(health: 1, enemyDistance: 600) == .weave)
  #expect(brain.decide(health: 1, enemyDistance: 300) == .orbit)
}

@Test func sameSeedGivesTheSameBattle() {
  let a = fight(shooter, cutter, seed: 7)
  let b = fight(shooter, cutter, seed: 7)
  #expect(a.outcome == b.outcome)
  #expect(a.elapsed == b.elapsed)
  #expect(a.left.position == b.left.position)
  #expect(a.right.health == b.right.health)
}

@Test func robotsStayInsideTheArena() {
  for seed in 0..<20 as Range<UInt64> {
    var battle = Battle(left: shooter, right: cutter, seed: seed)
    while battle.outcome == nil {
      _ = battle.step()
      for side in Side.allCases {
        let robot = battle[side]
        let radius = robot.blueprint.legs.radius
        #expect((radius...(Battle.arena.x - radius)).contains(robot.position.x))
        #expect((radius...(Battle.arena.y - radius)).contains(robot.position.y))
      }
    }
  }
}

@Test func shieldReducesDamage() {
  let attacker = robot()
  var shielded = Battle(left: attacker, right: robot(gadget: .shield), seed: 1)
  var bare = Battle(left: attacker, right: robot(gadget: .boost), seed: 1)
  // Four seconds is enough to meet and exchange several hits.
  for _ in 0..<240 {
    _ = shielded.step()
    _ = bare.step()
  }
  #expect(bare.right.health < bare.right.blueprint.legs.maxHealth)
  #expect(shielded.right.health > bare.right.health)
}

/// Two saws once traded every hit at the same moment, so the fight was decided before it began.
@Test func sawAgainstSawIsNotDecidedInAdvance() {
  for gadget in Gadget.allCases {
    let saw = Blueprint(name: "saw", legs: .balanced, weapon: .saw, gadget: gadget)
    let outcomes = (0..<100 as Range<UInt64>).map { fight(saw, saw, seed: $0).outcome }
    #expect(outcomes.filter { $0 == .won(.left) }.count > 25)
    #expect(outcomes.filter { $0 == .won(.right) }.count > 25)
  }
}

@Test func finishedBattleDoesNotChange() {
  var battle = fight(shooter, cutter, seed: 1)
  let elapsed = battle.elapsed
  #expect(battle.step().isEmpty)
  #expect(battle.elapsed == elapsed)
}

@Test func healthierRobotWinsWhenTimeRunsOut() {
  // Saws that only circle never touch, so the clock decides.
  var battle = Battle(left: robot(.orbit), right: robot(.orbit), seed: 1)
  battle[.right].health -= 10
  while battle.outcome == nil { _ = battle.step() }
  #expect(battle.elapsed >= Battle.timeLimit)
  #expect(battle.outcome == .won(.left))
}

@Test func equalHealthWhenTimeRunsOutIsADraw() {
  #expect(fight(robot(.orbit), robot(.orbit), seed: 1).outcome == .draw)
}

@Test func startingSideGivesNoAdvantage() {
  let outcomes = (0..<400 as Range<UInt64>).map { fight(shooter, shooter, seed: $0).outcome }
  let leftWins = outcomes.filter { $0 == .won(.left) }.count
  #expect((160...240).contains(leftWins))
}

/// Every build fights every other. No part may be a mistake to choose, or the only good choice.
@Test func everyPartIsWorthChoosing() {
  let builds = Legs.allCases.flatMap { legs in
    Weapon.allCases.flatMap { weapon in
      Gadget.allCases.map { gadget in
        Blueprint(name: "\(legs) \(weapon) \(gadget)", legs: legs, weapon: weapon, gadget: gadget)
      }
    }
  }
  var score = [Double](repeating: 0, count: builds.count)
  var time = 0.0
  var battles = 0.0
  for a in builds.indices {
    for b in builds.indices where b > a {
      for seed in 0..<40 as Range<UInt64> {
        // Swap sides so that the starting side cannot matter.
        let swapped = seed.isMultiple(of: 2)
        let battle =
          swapped
          ? fight(builds[b], builds[a], seed: seed) : fight(builds[a], builds[b], seed: seed)
        time += battle.elapsed
        battles += 1
        switch battle.outcome {
        case .won(let side): score[(side == .left) == swapped ? b : a] += 1
        default:
          score[a] += 0.5
          score[b] += 0.5
        }
      }
    }
  }
  let rates = score.map { $0 / Double((builds.count - 1) * 40) }
  for (build, rate) in zip(builds, rates).sorted(by: { $0.1 > $1.1 }) {
    print("win rate \(Int(rate * 100))%  \(build.name)")
  }
  print("average round \(time / battles)s")

  func average(_ hasPart: (Blueprint) -> Bool) -> Double {
    let with = zip(builds, rates).filter { hasPart($0.0) }.map(\.1)
    return with.reduce(0, +) / Double(with.count)
  }
  for legs in Legs.allCases {
    let rate = average { $0.legs == legs }
    print("legs \(legs) \(rate)")
    #expect((0.4...0.6).contains(rate))
  }
  for weapon in Weapon.allCases {
    let rate = average { $0.weapon == weapon }
    print("weapon \(weapon) \(rate)")
    #expect((0.4...0.6).contains(rate))
  }
  for gadget in Gadget.allCases {
    let rate = average { $0.gadget == gadget }
    print("gadget \(gadget) \(rate)")
    #expect((0.4...0.6).contains(rate))
  }
  #expect(rates.allSatisfy { (0.25...0.75).contains($0) })
  #expect((8...35).contains(time / battles))
}
