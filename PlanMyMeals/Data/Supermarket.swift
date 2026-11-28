import Foundation
import SwiftData

/// A supermarket where I may shop (CLAUDE.md, 4.6).
@Model
final class Supermarket {
    /// Stable identifier, e.g. "continente".
    var key: String = ""
    var name: String = ""
    /// Whether I shop there: only chosen stores get items.
    var isSelected: Bool = false
    var sortIndex: Int = 0
    /// Raw values of the `StoreSection`s bought here when more than one store is chosen.
    var sectionValues: [String] = []

    init(key: String, name: String, isSelected: Bool, sortIndex: Int) {
        self.key = key
        self.name = name
        self.isSelected = isSelected
        self.sortIndex = sortIndex
    }
}

extension Supermarket {
    /// The usual Portuguese chains (Auchan includes the old Minipreço shops) and "Outro" for markets and
    /// butchers. Continente and Pingo Doce, where I usually shop, start chosen.
    static let defaults: [(key: String, name: String, isSelected: Bool)] = [
        ("continente", "Continente", true),
        ("pingo-doce", "Pingo Doce", true),
        ("lidl", "Lidl", false),
        ("auchan", "Auchan", false),
        ("mercadona", "Mercadona", false),
        ("intermarche", "Intermarché", false),
        ("aldi", "Aldi", false),
        ("el-corte-ingles", "El Corte Inglés", false),
        ("outro", "Outro (mercado, talho)", false),
    ]

    /// Adds the default supermarkets missing from the store, leaving the others as they are.
    static func insertDefaults(into context: ModelContext) throws {
        let existing = Set(try context.fetch(FetchDescriptor<Supermarket>()).map(\.key))
        for (index, store) in defaults.enumerated() where !existing.contains(store.key) {
            context.insert(Supermarket(key: store.key, name: store.name, isSelected: store.isSelected, sortIndex: index))
        }
        if context.hasChanges {
            try context.save()
        }
    }

    var sections: Set<StoreSection> {
        Set(sectionValues.compactMap(StoreSection.init(rawValue:)))
    }

    var choice: StoreChoice {
        StoreChoice(key: key, name: name, sections: sections)
    }

    /// Buys `section` at `store` from now on, and at no other store.
    static func assign(_ section: StoreSection, to store: Supermarket, among stores: [Supermarket]) {
        for other in stores {
            other.sectionValues.removeAll { $0 == section.rawValue }
        }
        store.sectionValues.append(section.rawValue)
    }
}
