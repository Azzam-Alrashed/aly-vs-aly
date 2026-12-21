import Testing

@testable import BattleCore

@Test func firstToTwoWinsTheMatch() {
  var match = Match()
  match.record(.won(.left))
  match.record(.won(.right))
  #expect(match.result == nil)
  match.record(.won(.right))
  #expect(match.result == .won(.right))
}

@Test func drawsDoNotCount() {
  var match = Match()
  match.record(.draw)
  #expect(match.wins(.left) == 0)
  #expect(match.wins(.right) == 0)
  #expect(match.result == nil)
}

@Test func nothingCountsAfterTheMatchIsWon() {
  var match = Match()
  for _ in 0..<3 { match.record(.won(.left)) }
  #expect(match.wins(.left) == 2)
}

@Test func matchWithOnlyDrawsStillEnds() {
  var match = Match()
  for _ in 0..<Match.maxRounds { match.record(.draw) }
  #expect(match.result == .draw)
}

@Test func oneWinIsEnoughWhenTheRoundsRunOut() {
  var match = Match()
  match.record(.won(.right))
  for _ in 1..<Match.maxRounds { match.record(.draw) }
  #expect(match.result == .won(.right))
}
