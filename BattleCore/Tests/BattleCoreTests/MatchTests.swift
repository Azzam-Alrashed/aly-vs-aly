import Testing

@testable import BattleCore

@Test func firstToTwoWinsTheMatch() {
  var match = Match()
  match.record(.won(.left))
  match.record(.won(.right))
  #expect(match.winner == nil)
  match.record(.won(.right))
  #expect(match.winner == .right)
}

@Test func drawsDoNotCount() {
  var match = Match()
  match.record(.draw)
  #expect(match == Match())
}

@Test func nothingCountsAfterTheMatchIsWon() {
  var match = Match()
  for _ in 0..<3 { match.record(.won(.left)) }
  #expect(match.wins(.left) == 2)
}
