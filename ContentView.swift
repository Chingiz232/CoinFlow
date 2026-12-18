import Foundation
import SwiftUI
import SwiftData

struct ContentView: View {
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]

    var body: some View {
        let now = Date.now
        let calendar = weekCalendar
        let current = expensesInWeek(containing: now, calendar: calendar)
        let previous = calendar.date(byAdding: .day, value: -7, to: now)
            .map { expensesInWeek(containing: $0, calendar: calendar) } ?? []
        let total = current.reduce(0) { $0 + $1.amount }
        let previousTotal = previous.reduce(0) { $0 + $1.amount }

        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Потрачено за неделю")
                            .foregroundStyle(.secondary)
                        Text(tenge(total))
                            .font(.largeTitle.bold())
                        Text(comparison(total - previousTotal))
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                }

                Section("Топ-3 категории") {
                    ForEach(categoryTotals(for: current)) { item in
                        VStack(spacing: 6) {
                            HStack {
                                Text(item.category.rawValue)
                                Spacer()
                                Text(tenge(item.amount)).foregroundStyle(.secondary)
                            }
                            ProgressView(value: Double(item.amount),
                                         total: Double(max(total, 1)))
                        }
                    }
                }

                Section {
                    NavigationLink {
                        NewExpenseView()
                    } label: {
                        Label("Добавить трату", systemImage: "plus.circle.fill")
                            .font(.headline)
                            .foregroundStyle(.orange)
                    }
                }

                Section("Последние траты") {
                    if expenses.isEmpty {
                        Text("Пока нет трат. Добавьте первую запись.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(expenses) { expense in
                        NavigationLink {
                            ExpenseDetailView(expense: expense)
                        } label: {
                            ExpenseRow(expense: expense)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Эта неделя")
        }
        .tint(.orange)
    }

    private var weekCalendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = .current
        return calendar
    }

    private func expensesInWeek(containing date: Date, calendar: Calendar) -> [Expense] {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else {
            return []
        }
        return expenses.filter { $0.date >= week.start && $0.date < week.end }
    }

    private func comparison(_ difference: Int) -> String {
        if difference == 0 { return "Столько же, сколько на прошлой неделе" }
        let direction = difference > 0 ? "больше" : "меньше"
        return "На \(tenge(abs(difference))) \(direction), чем на прошлой неделе"
    }

    private func categoryTotals(for expenses: [Expense]) -> [CategoryTotal] {
        ExpenseCategory.allCases.map { category in
            let amount = expenses.filter { $0.categoryName == category.rawValue }
                .reduce(0) { $0 + $1.amount }
            return CategoryTotal(category: category, amount: amount)
        }
        .sorted {
            if $0.amount == $1.amount {
                return $0.category.rawValue < $1.category.rawValue
            }
            return $0.amount > $1.amount
        }
    }
}

private struct CategoryTotal: Identifiable {
    let category: ExpenseCategory
    let amount: Int
    var id: ExpenseCategory { category }
}

private func tenge(_ amount: Int) -> String {
    amount.formatted(.number.locale(Locale(identifier: "ru_RU"))) + " ₸"
}

private struct ExpenseRow: View {
    let expense: Expense

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(expense.title)
                let date = expense.date.formatted(
                    .dateTime.day().month().locale(Locale(identifier: "ru_RU"))
                )
                Text(expense.categoryName + " · " + date)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(tenge(expense.amount))
                .monospacedDigit()
                .fixedSize()
        }
    }
}

private struct ExpenseDetailView: View {
    let expense: Expense

    var body: some View {
        List {
            LabeledContent("Название", value: expense.title)
            LabeledContent("Категория", value: expense.categoryName)
            LabeledContent("Сумма", value: tenge(expense.amount))
            LabeledContent("Дата", value: expense.date.formatted(
                .dateTime.day().month(.wide).year().locale(Locale(identifier: "ru_RU"))
            ))
        }
        .navigationTitle("Детали траты")
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct NewExpenseView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @State private var amountText = ""
    @State private var selectedCategory: ExpenseCategory? = nil
    @State private var title = ""
    @State private var showsSaveError = false

    private var validAmount: Int? {
        let input = amountText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (1...9).contains(input.utf8.count),
              input.utf8.allSatisfy({ (48...57).contains($0) }),
              let amount = Int(input), amount > 0 else { return nil }
        return amount
    }

    var body: some View {
        Form {
            Section("Сумма") {
                TextField("0 ₸", text: $amountText)
                    .font(.largeTitle.bold())
                    .keyboardType(.numberPad)
                    .accessibilityLabel("Сумма в тенге")
            }
            Section {
                Picker("Категория", selection: $selectedCategory) {
                    Text("Выберите категорию").tag(nil as ExpenseCategory?)
                    ForEach(ExpenseCategory.allCases) { category in
                        Text(category.rawValue).tag(Optional(category))
                    }
                }
                .pickerStyle(.menu)
            }
            Section("Что купили? (необязательно)") {
                TextField("Например, кофе", text: $title)
            }
        }
        .navigationTitle("Новая трата")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить", action: save)
                    .disabled(validAmount == nil || selectedCategory == nil)
            }
        }
        .alert("Не удалось сохранить трату", isPresented: $showsSaveError) {
            Button("Понятно", role: .cancel) {}
        } message: {
            Text("Введённые данные остались в форме. Попробуйте сохранить ещё раз.")
        }
    }

    private func save() {
        guard let amount = validAmount, let category = selectedCategory else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let expense = Expense(title: trimmed.isEmpty ? category.rawValue : trimmed,
                              category: category, amount: amount)
        modelContext.insert(expense)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            showsSaveError = true
        }
    }
}
