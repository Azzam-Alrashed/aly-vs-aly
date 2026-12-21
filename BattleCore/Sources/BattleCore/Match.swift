/// Best of three: the first side to win two rounds wins. A drawn round counts for nobody.
public struct Match: Equatable, Sendable {
  public static let winsNeeded = 2
  /// Drawn rounds are replayed, but not forever: two identical robots could always draw.
  public static let maxRounds = 5

  public private(set) var leftWins = 0
  public private(set) var rightWins = 0
  public private(set) var roundsPlayed = 0

  public init() {}

  public func wins(_ side: Side) -> Int { side == .left ? leftWins : rightWins }

  /// Nil while the match is still going.
  public var result: Outcome? {
    let isDecided = max(leftWins, rightWins) >= Self.winsNeeded
    guard isDecided || roundsPlayed >= Self.maxRounds else { return nil }
    if leftWins == rightWins { return .draw }
    return .won(leftWins > rightWins ? .left : .right)
  }

  public mutating func record(_ outcome: Outcome) {
    guard result == nil else { return }
    roundsPlayed += 1
    switch outcome {
    case .won(.left): leftWins += 1
    case .won(.right): rightWins += 1
    case .draw: break
    }
  }
}
