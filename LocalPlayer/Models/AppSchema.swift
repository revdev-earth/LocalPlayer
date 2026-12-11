import SwiftData

enum AppSchema {
    static let models: [any PersistentModel.Type] = [
        Track.self, Album.self, Playlist.self, Folder.self,
        CollectionTrack.self, FolderItem.self,
        PlaybackState.self, ListeningHistory.self, LinkedFolder.self
    ]

    static func makeContainer(inMemory: Bool = false) throws -> ModelContainer {
        let schema = Schema(models)
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: inMemory)
        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
