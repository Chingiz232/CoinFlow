import Foundation
import SwiftData

enum ExpenseCategory: String, CaseIterable, Identifiable {
    case food = "Еда"
    case transport = "Транспорт"
    case other = "Прочее"

    var id: Self { self }
}

@Model
final class Expense {
    @Attribute(.unique) var id: UUID
    var title: String
    var categoryName: String
    var amount: Int
    var date: Date

    init(title: String, category: ExpenseCategory, amount: Int, date: Date = .now) {
        id = UUID()
        self.title = title
        categoryName = category.rawValue
        self.amount = amount
        self.date = date
    }
}
