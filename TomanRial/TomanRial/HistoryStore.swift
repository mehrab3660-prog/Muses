import Foundation
import SwiftUI

struct HistoryItem: Codable, Identifiable, Equatable {
    var id = UUID()
    var text: String
    var rial: UInt64
    var isToman: Bool
    var date = Date()
}

/// Last 20 conversions, saved locally in UserDefaults (no network).
final class HistoryStore: ObservableObject {
    @Published private(set) var items: [HistoryItem] = []
    private let key = "history.v1"
    private let limit = 20

    init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            items = decoded
        }
    }

    func add(text: String, rial: UInt64, isToman: Bool) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        items.removeAll { $0.rial == rial && $0.isToman == isToman }
        items.insert(HistoryItem(text: trimmed, rial: rial, isToman: isToman), at: 0)
        if items.count > limit { items = Array(items.prefix(limit)) }
        save()
    }

    func delete(_ item: HistoryItem) {
        items.removeAll { $0.id == item.id }
        save()
    }

    func clear() {
        items = []
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
