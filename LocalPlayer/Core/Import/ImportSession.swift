import Foundation
import Observation

/// Observable progress of a running import, shown by `ImportProgressView`.
@Observable
final class ImportSession {
    var total = 0
    var processed = 0
    var imported = 0
    var duplicates = 0
    var incompatible = 0
    var failed = 0
    var currentName = ""
    var isRunning = false
    var wasCancelled = false
    var isFinished = false
    var incompatibleNames: [String] = []

    var fraction: Double {
        total == 0 ? 0 : min(Double(processed) / Double(total), 1)
    }

    func reset() {
        total = 0
        processed = 0
        imported = 0
        duplicates = 0
        incompatible = 0
        failed = 0
        currentName = ""
        isRunning = false
        wasCancelled = false
        isFinished = false
        incompatibleNames = []
    }
}
