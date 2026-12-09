import SwiftUI

/// Shared row layout for playlists, albums, folders and artists.
struct CollectionRow<Trailing: View>: View {
    let title: String
    let subtitle: Text
    let artwork: ArtworkSource
    var symbol: String = "music.note"
    var artworkSize: CGFloat = AppSize.playlistArtwork
    var isCircle = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: AppSpacing.medium) {
            ArtworkView(
                source: artwork,
                size: artworkSize,
                cornerRadius: isCircle ? artworkSize / 2 : AppSize.cardRadius,
                symbol: symbol
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                    .appFont(.itemTitle)
                    .foregroundStyle(AppColors.textPrimary)
                    .lineLimit(1)
                subtitle
                    .appFont(.secondary)
                    .foregroundStyle(AppColors.textSecondary)
                    .lineLimit(1)
            }
            Spacer(minLength: AppSpacing.small)
            trailing()
        }
        .frame(minHeight: artworkSize)
        .contentShape(Rectangle())
    }
}

struct PlaylistRow<Trailing: View>: View {
    let title: String
    let subtitle: Text
    let artwork: ArtworkSource
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        CollectionRow(title: title, subtitle: subtitle, artwork: artwork, symbol: "music.note.list", trailing: trailing)
    }
}

struct AlbumRow<Trailing: View>: View {
    let title: String
    let subtitle: Text
    let artwork: ArtworkSource
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        CollectionRow(title: title, subtitle: subtitle, artwork: artwork, symbol: "square.stack", trailing: trailing)
    }
}

struct FolderRow<Trailing: View>: View {
    let title: String
    let subtitle: Text
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        CollectionRow(title: title, subtitle: subtitle, artwork: .empty, symbol: "folder.fill", trailing: trailing)
    }
}

struct ArtistRow<Trailing: View>: View {
    let name: String
    let subtitle: Text
    let artwork: ArtworkSource
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        CollectionRow(
            title: name, subtitle: subtitle, artwork: artwork, symbol: "music.mic",
            artworkSize: AppSize.playlistArtwork, isCircle: true, trailing: trailing
        )
    }
}

extension CollectionRow where Trailing == EmptyView {
    init(title: String, subtitle: Text, artwork: ArtworkSource, symbol: String = "music.note",
         artworkSize: CGFloat = AppSize.playlistArtwork, isCircle: Bool = false) {
        self.init(title: title, subtitle: subtitle, artwork: artwork, symbol: symbol,
                  artworkSize: artworkSize, isCircle: isCircle) { EmptyView() }
    }
}
