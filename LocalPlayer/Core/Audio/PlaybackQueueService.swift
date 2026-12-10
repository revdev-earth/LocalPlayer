import Foundation
import SwiftUI // Array.move(fromOffsets:toOffset:)

/// Pure queue logic: play order, shuffle and repeat. It is independent from the
/// playlist/album it was created from, so editing the queue never touches the source.
nonisolated struct PlaybackQueueService {
    /// Order before shuffling (restored when shuffle is turned off).
    private(set) var originalOrder: [UUID] = []
    /// Actual play order.
    private(set) var order: [UUID] = []
    private(set) var index = 0
    private(set) var isShuffled = false
    var repeatMode: RepeatMode = .off

    var currentID: UUID? { order.indices.contains(index) ? order[index] : nil }

    var upNextIDs: [UUID] {
        index + 1 < order.count ? Array(order[(index + 1)...]) : []
    }

    var isEmpty: Bool { order.isEmpty }

    var hasPrevious: Bool { index > 0 }

    // MARK: - Loading

    mutating func load(ids: [UUID], startIndex: Int, shuffle: Bool) {
        guard !ids.isEmpty else { clear(); return }
        let start = min(max(startIndex, 0), ids.count - 1)
        originalOrder = ids
        isShuffled = shuffle
        if shuffle {
            // The chosen song plays first, the rest follows in random order.
            var rest = ids
            let first = rest.remove(at: start)
            order = [first] + rest.shuffled()
            index = 0
        } else {
            order = ids
            index = start
        }
    }

    mutating func restore(order: [UUID], originalOrder: [UUID], index: Int, shuffled: Bool, repeatMode: RepeatMode) {
        self.order = order
        self.originalOrder = originalOrder.isEmpty ? order : originalOrder
        self.index = order.isEmpty ? 0 : min(max(index, 0), order.count - 1)
        self.isShuffled = shuffled
        self.repeatMode = repeatMode
    }

    mutating func clear() {
        order = []
        originalOrder = []
        index = 0
    }

    // MARK: - Shuffle

    mutating func setShuffle(_ enabled: Bool) {
        guard enabled != isShuffled, !order.isEmpty else { isShuffled = enabled; return }
        if enabled {
            // Keep what was already played and the current song; shuffle only what is coming.
            let head = Array(order[...index])
            let tail = Array(order[(index + 1)...]).shuffled()
            order = head + tail
        } else {
            let current = currentID
            order = originalOrder
            index = current.flatMap { order.firstIndex(of: $0) } ?? 0
        }
        isShuffled = enabled
    }

    // MARK: - Navigation

    /// Moves to the next song. `automatic` is true when the previous song ended by itself.
    /// Returns false when the end of the queue was reached and playback should stop.
    mutating func advance(automatic: Bool) -> Bool {
        guard !order.isEmpty else { return false }
        if automatic && repeatMode == .one { return true }
        if index + 1 < order.count {
            index += 1
            return true
        }
        guard repeatMode == .all else { return false }
        if isShuffled && order.count > 1 {
            // New random round that does not start with the song that just played.
            let last = order[index]
            var reshuffled = order.shuffled()
            if reshuffled[0] == last { reshuffled.swapAt(0, reshuffled.count - 1) }
            order = reshuffled
        }
        index = 0
        return true
    }

    /// Moves to the previous song. Returns false when there is none.
    mutating func goBack() -> Bool {
        if index > 0 {
            index -= 1
            return true
        }
        if repeatMode == .all, order.count > 1 {
            index = order.count - 1
            return true
        }
        return false
    }

    mutating func jump(to newIndex: Int) {
        guard order.indices.contains(newIndex) else { return }
        index = newIndex
    }

    // MARK: - Editing

    mutating func playNext(_ id: UUID) {
        guard !order.isEmpty else { load(ids: [id], startIndex: 0, shuffle: false); return }
        order.insert(id, at: index + 1)
        if let current = currentID, let position = originalOrder.firstIndex(of: current) {
            originalOrder.insert(id, at: position + 1)
        } else {
            originalOrder.append(id)
        }
    }

    mutating func append(_ id: UUID) {
        guard !order.isEmpty else { load(ids: [id], startIndex: 0, shuffle: false); return }
        order.append(id)
        originalOrder.append(id)
    }

    /// Removes an upcoming song. `offset` is relative to `upNextIDs`.
    mutating func removeUpNext(at offset: Int) {
        let position = index + 1 + offset
        guard order.indices.contains(position), position > index else { return }
        let id = order.remove(at: position)
        if let original = originalOrder.firstIndex(of: id) { originalOrder.remove(at: original) }
    }

    /// Drops every upcoming song and keeps the current one.
    mutating func clearUpNext() {
        guard !order.isEmpty else { return }
        order = Array(order[...index])
        originalOrder = order
    }

    /// Starts an upcoming song without losing the ones before it: the chosen song moves in front of
    /// them, so after it plays the skipped songs follow in their order. `offset` is relative to `upNextIDs`.
    mutating func playUpNext(at offset: Int) {
        let position = index + 1 + offset
        guard order.indices.contains(position), position > index else { return }
        let id = order.remove(at: position)
        order.insert(id, at: index + 1)
        if !isShuffled { originalOrder = order }
        index += 1
    }

    mutating func moveUpNext(from source: IndexSet, to destination: Int) {
        guard index + 1 <= order.count else { return }
        var tail = Array(order[(index + 1)...])
        tail.move(fromOffsets: source, toOffset: destination)
        order = Array(order[...index]) + tail
        if !isShuffled { originalOrder = order }
    }

    /// Drops every occurrence of a deleted song. Returns true when the current song was removed.
    mutating func remove(trackID: UUID) -> Bool {
        let currentWasRemoved = currentID == trackID
        let removedBefore = order[..<min(index, order.count)].filter { $0 == trackID }.count
        order.removeAll { $0 == trackID }
        originalOrder.removeAll { $0 == trackID }
        if order.isEmpty {
            index = 0
        } else if currentWasRemoved {
            index = min(max(index - removedBefore, 0), order.count - 1)
        } else {
            index = max(index - removedBefore, 0)
        }
        return currentWasRemoved
    }
}
