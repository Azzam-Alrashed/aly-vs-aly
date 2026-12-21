import BattleCore
import SwiftUI

/// Colors and Arabic words for the things in BattleCore.

extension Side {
  var color: Color { Color(uiColor) }
  var uiColor: UIColor { self == .left ? .systemCyan : .systemRed }
}

extension Tactic {
  var title: String {
    switch self {
    case .charge: "يهجم"
    case .weave: "يراوغ"
    case .retreat: "ينسحب"
    case .orbit: "يحوم"
    }
  }
}

/// A part the player can choose. Each has something good and something bad about it.
protocol Part: Hashable, CaseIterable {
  var title: String { get }
  var symbol: String { get }
  var strength: String { get }
  var weakness: String { get }
}

extension Legs: Part {
  var title: String {
    switch self {
    case .fast: "سريعة"
    case .balanced: "متوازنة"
    case .strong: "قوية"
    }
  }

  var symbol: String {
    switch self {
    case .fast: "hare.fill"
    case .balanced: "figure.walk"
    case .strong: "tortoise.fill"
    }
  }

  var strength: String {
    switch self {
    case .fast: "أسرع رجل"
    case .balanced: "سرعة ودم وسط"
    case .strong: "دمها كثير"
    }
  }

  var weakness: String {
    switch self {
    case .fast: "دمها قليل"
    case .balanced: "ما تتميز بشيء"
    case .strong: "بطيئة"
    }
  }
}

extension Weapon: Part {
  var title: String { self == .rocket ? "صواريخ" : "منشار" }
  var symbol: String { self == .rocket ? "flame.fill" : "gearshape.fill" }
  var strength: String { self == .rocket ? "تضرب من بعيد" : "ضربته أقوى" }
  var weakness: String { self == .rocket ? "ممكن تخطي" : "لازم يقرّب" }
}

extension Gadget: Part {
  var title: String { self == .shield ? "درع" : "دفعة سرعة" }
  var symbol: String { self == .shield ? "shield.fill" : "bolt.fill" }
  var strength: String { self == .shield ? "يصد أغلب الضرر" : "يلحق أو يهرب بسرعة" }
  var weakness: String { self == .shield ? "ينطفي بسرعة" : "ما تحميه" }
}
