/// Best of three: the first side to win two rounds wins. A drawn round counts for nobody.
public struct Match: Equatable, Sendable {
  public static let winsNeeded = 2

  public private(set) var leftWins = 0
  public private(set) var rightWins = 0

  public init() {}

  public func wins(_ side: Side) -> Int { side == .left ? leftWins : rightWins }

  public var winner: Side? { Side.allCases.first { wins($0) >= Self.winsNeeded } }

  public mutating func record(_ outcome: Outcome) {
    guard winner == nil, case .won(let side) = outcome else { return }
    if side == .left { leftWins += 1 } else { rightWins += 1 }
  }
}
