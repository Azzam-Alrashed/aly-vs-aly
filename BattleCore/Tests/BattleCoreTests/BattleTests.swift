import Testing

@testable import BattleCore

/// Runs a whole battle and returns its final state.
private func fight(_ left: Blueprint, _ right: Blueprint, seed: UInt64) -> Battle {
  var battle = Battle(left: left, right: right, seed: seed)
  while battle.outcome == nil { _ = battle.step() }
  return battle
}

private func robot(
  chassis: Chassis = .heavy, weapon: Weapon = .saw, gadget: Gadget = .boost,
  _ tactic: Tactic = .charge
) -> Blueprint {
  Blueprint(
    name: "test", chassis: chassis, weapon: weapon, gadget: gadget,
    brain: Brain(rules: [], otherwise: tactic))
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
  let a = fight(.falcon, .mountain, seed: 7)
  let b = fight(.falcon, .mountain, seed: 7)
  #expect(a.outcome == b.outcome)
  #expect(a.elapsed == b.elapsed)
  #expect(a.left.position == b.left.position)
  #expect(a.right.health == b.right.health)
}

@Test func robotsStayInsideTheArena() {
  for seed in 0..<20 as Range<UInt64> {
    var battle = Battle(left: .falcon, right: .mountain, seed: seed)
    while battle.outcome == nil {
      _ = battle.step()
      for side in Side.allCases {
        let robot = battle[side]
        let radius = robot.blueprint.chassis.radius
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
  #expect(bare.right.health < bare.right.blueprint.chassis.maxHealth)
  #expect(shielded.right.health > bare.right.health)
}

@Test func equalRobotsFallTogether() {
  // Same parts, both charging: they trade every hit, so neither side may have an edge.
  #expect(fight(robot(), robot(), seed: 3).outcome == .draw)
}

@Test func finishedBattleDoesNotChange() {
  var battle = fight(.falcon, .mountain, seed: 1)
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
  let outcomes = (0..<400 as Range<UInt64>).map { fight(.falcon, .falcon, seed: $0).outcome }
  let leftWins = outcomes.filter { $0 == .won(.left) }.count
  #expect((160...240).contains(leftWins))
}

/// The point of the prototype: rounds should be close, short, and not decided in advance.
@Test func readyRobotsAreBalanced() {
  let battles = (0..<400 as Range<UInt64>).map { seed in
    // Swap sides so that this also covers any advantage from the starting side.
    seed.isMultiple(of: 2)
      ? fight(.falcon, .mountain, seed: seed) : fight(.mountain, .falcon, seed: seed)
  }
  let falconWins = battles.filter {
    guard case .won(let side) = $0.outcome else { return false }
    return $0[side].blueprint == .falcon
  }.count
  let average = battles.map(\.elapsed).reduce(0, +) / Double(battles.count)
  let timeouts = battles.filter { $0.elapsed >= Battle.timeLimit }.count
  print("falcon wins \(falconWins)/400, average \(average)s, timeouts \(timeouts)")
  #expect((160...240).contains(falconWins))
  #expect((10...35).contains(average))
  #expect(timeouts < 20)
}
