import SwiftData

extension PersistentModel {
    /// Writes `value` only when it differs from the stored one, so the seed importers don't mark
    /// unchanged models as changed and save them again on every launch.
    nonisolated func setIfChanged<Value: Equatable>(_ keyPath: ReferenceWritableKeyPath<Self, Value>, _ value: Value) {
        if self[keyPath: keyPath] != value {
            self[keyPath: keyPath] = value
        }
    }
}
