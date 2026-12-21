import Testing

@testable import BattleCore

@MainActor
struct MatchModelTests {
  private let frame = 1.0 / 60

  /// Runs frames until `done` is true, and gives up after ten simulated minutes.
  private func run(_ model: MatchModel, until done: () -> Bool) {
    for _ in 0..<36_000 where !done() { _ = model.advance(by: frame) }
  }

  @Test func countdownLeadsToTheFight() {
    let model = MatchModel()
    #expect(model.phase == .countdown(secondsLeft: 3))
    _ = model.advance(by: 2)
    #expect(model.phase == .countdown(secondsLeft: 1))
    #expect(model.battle.elapsed == 0)
    _ = model.advance(by: 1)
    #expect(model.phase == .fighting)
  }

  /// Uneven ticks look like stuttering on the screen.
  @Test func everyFrameRunsExactlyOneTick() {
    let model = MatchModel()
    run(model) { model.phase == .fighting }
    // Frame lengths as the scene computes them: differences between large clock values.
    var clock = 12_345.678
    for _ in 0..<120 {
      let next = clock + frame
      let before = model.battle.elapsed
      _ = model.advance(by: next - clock)
      clock = next
      #expect(abs(model.battle.elapsed - before - Battle.tick) < 1e-9)
    }
  }

  @Test func matchEndsWithTheRightWinnerAndCanRestart() {
    let model = MatchModel()
    run(model) { model.match.winner != nil }
    guard let winner = model.match.winner else {
      Issue.record("The match never ended")
      return
    }
    run(model) { model.phase == .matchOver(winner) }
    #expect(model.phase == .matchOver(winner))
    #expect(model.match.wins(winner) == Match.winsNeeded)

    let round = model.round
    model.restart()
    #expect(model.match == Match())
    #expect(model.phase == .countdown(secondsLeft: 3))
    #expect(model.battle.elapsed == 0)
    #expect(model.round == round + 1)
  }
}
