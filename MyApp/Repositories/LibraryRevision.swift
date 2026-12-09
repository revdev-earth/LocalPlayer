import Observation

/// Increments whenever library data changes. Views key their loading task on `value`
/// so every screen refreshes after an import, edit or delete.
@Observable
final class LibraryRevision {
    private(set) var value = 0

    func bump() {
        value += 1
    }
}
