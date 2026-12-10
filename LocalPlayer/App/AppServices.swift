import Observation
import SwiftData

/// Composition root. Creates every service once and shares it with the whole app,
/// so there is a single player, a single import service and one source of truth per domain.
@Observable
final class AppServices {
    let context: ModelContext
    let revision: LibraryRevision

    let tracks: TrackRepository
    let collections: CollectionTrackRepository

    let artwork: ArtworkService
    let history: HistoryService
    let tags: TagService
    let favorites: FavoritesService
    let playlists: PlaylistService
    let albums: AlbumService
    let folders: FolderService
    let library: LibraryService
    let search: SearchService
    let importer: FileImportService
    let player: AudioPlayerService
    let support = SupportService()
    private let remoteCommands = RemoteCommandService()

    init(context: ModelContext) {
        self.context = context
        let revision = LibraryRevision()
        self.revision = revision

        StorageService.shared.ensureDirectories()

        let tracks = TrackRepository(context: context, revision: revision)
        let collections = CollectionTrackRepository(context: context)
        self.tracks = tracks
        self.collections = collections

        let artwork = ArtworkService()
        let history = HistoryService(context: context)
        let tags = TagService(context: context, tracks: tracks, revision: revision)
        let favorites = FavoritesService(context: context, tracks: tracks, revision: revision)
        let playlists = PlaylistService(context: context, collections: collections, tracks: tracks, artwork: artwork, revision: revision)
        let albums = AlbumService(context: context, collections: collections, tracks: tracks, artwork: artwork, revision: revision)
        let folders = FolderService(context: context, playlists: playlists, albums: albums, revision: revision)
        let library = LibraryService(
            context: context, tracks: tracks, collections: collections, tags: tags,
            history: history, artwork: artwork, revision: revision
        )
        let search = SearchService(tracks: tracks, library: library, playlists: playlists, albums: albums, folders: folders, tags: tags)
        let importer = FileImportService(context: context)
        let player = AudioPlayerService(context: context, history: history)

        self.artwork = artwork
        self.history = history
        self.tags = tags
        self.favorites = favorites
        self.playlists = playlists
        self.albums = albums
        self.folders = folders
        self.library = library
        self.search = search
        self.importer = importer
        self.player = player

        // Cross-service wiring.
        importer.onLibraryChanged = { revision.bump() }
        importer.onLinkedFilesMissing = { [weak library] tracks in library?.delete(tracks, rememberRemoval: false) }
        player.onLibraryChanged = { revision.bump() }
        library.onTrackDeleted = { [weak player] id in player?.trackWasDeleted(id) }
        playlists.onWillDelete = { [weak folders] id in folders?.removeReferences(toItemID: id) }
        albums.onWillDelete = { [weak folders] id in folders?.removeReferences(toItemID: id) }

        remoteCommands.configure(player: player)
        // Linked folders must be open before the player restores a song that lives in one.
        for folder in (try? context.fetch(FetchDescriptor<LinkedFolder>())) ?? [] {
            _ = LinkedFolderAccess.shared.open(id: folder.id, bookmark: folder.bookmarkData)
        }
        player.restoreSession()
        importer.syncLinkedFolders()
    }

    /// Container for SwiftUI previews and tests: in-memory, no files.
    static func preview() -> AppServices {
        let container = try! AppSchema.makeContainer(inMemory: true)
        return AppServices(context: container.mainContext)
    }
}
