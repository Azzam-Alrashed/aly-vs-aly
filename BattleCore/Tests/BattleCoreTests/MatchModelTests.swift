import Testing

@testable import BattleCore

@MainActor
struct MatchModelTests {
  private let frame = 1.0 / 60

  private func makeModel() -> MatchModel {
    MatchModel(
      left: Blueprint(name: "left", legs: .fast), right: Blueprint(name: "right", weapon: .saw))
  }

  /// Runs frames until `done` is true, and gives up after ten simulated minutes.
  private func run(_ model: MatchModel, until done: () -> Bool) {
    for _ in 0..<36_000 where !done() { _ = model.advance(by: frame) }
  }

  @Test func countdownLeadsToTheFight() {
    let model = makeModel()
    #expect(model.phase == .countdown(secondsLeft: 3))
    _ = model.advance(by: 2)
    #expect(model.phase == .countdown(secondsLeft: 1))
    #expect(model.battle.elapsed == 0)
    _ = model.advance(by: 1)
    #expect(model.phase == .fighting)
  }

  /// Uneven ticks look like stuttering on the screen.
  @Test func everyFrameRunsExactlyOneTick() {
    let model = makeModel()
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

  /// On a 120 Hz screen, half of the frames have no tick. The robots must still move.
  @Test func robotsMoveSmoothlyBetweenTicks() {
    let model = makeModel()
    run(model) { model.phase == .fighting }
    for _ in 0..<60 { _ = model.advance(by: frame / 2) }
    var steps: [Double] = []
    for _ in 0..<20 {
      let before = model.position(of: .left)
      _ = model.advance(by: frame / 2)
      steps.append((model.position(of: .left) - before).length)
    }
    #expect(steps.allSatisfy { $0 > 0 })
    #expect(steps.max()! < steps.min()! * 1.5)
  }

  @Test func matchEndsWithTheRightWinnerAndCanRestart() {
    let model = makeModel()
    run(model) { model.match.result != nil }
    guard let result = model.match.result else {
      Issue.record("The match never ended")
      return
    }
    run(model) { model.phase == .matchOver(result) }
    #expect(model.phase == .matchOver(result))

    let round = model.round
    model.restart()
    #expect(model.match == Match())
    #expect(model.phase == .countdown(secondsLeft: 3))
    #expect(model.battle.elapsed == 0)
    #expect(model.round == round + 1)
  }
}
