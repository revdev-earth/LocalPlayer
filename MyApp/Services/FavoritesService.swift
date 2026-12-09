import Foundation
import SwiftData
import SwiftUI // IndexSet-based Array.move

/// Favorites are a flag on `Track` plus an explicit manual position.
/// Newly favorited songs go to the top of the list.
final class FavoritesService {
    private let context: ModelContext
    private let tracks: TrackRepository
    private let revision: LibraryRevision

    init(context: ModelContext, tracks: TrackRepository, revision: LibraryRevision) {
        self.context = context
        self.tracks = tracks
        self.revision = revision
    }

    func favorites() -> [Track] {
        tracks.favorites()
    }

    func count() -> Int {
        let descriptor = FetchDescriptor<Track>(predicate: #Predicate { $0.isFavorite })
        return (try? context.fetchCount(descriptor)) ?? 0
    }

    func toggle(_ track: Track) {
        setFavorite([track], to: !track.isFavorite)
    }

    func setFavorite(_ list: [Track], to value: Bool) {
        let topPosition = (tracks.favorites().first?.favoritePosition ?? 0) - 1
        var position = topPosition
        for track in list where track.isFavorite != value {
            track.isFavorite = value
            if value {
                track.favoritePosition = position
                position -= 1
            }
        }
        save()
    }

    func move(from source: IndexSet, to destination: Int) {
        var list = tracks.favorites()
        list.move(fromOffsets: source, toOffset: destination)
        for (position, track) in list.enumerated() {
            track.favoritePosition = position
        }
        save()
    }

    private func save() {
        try? context.save()
        revision.bump()
    }
}
