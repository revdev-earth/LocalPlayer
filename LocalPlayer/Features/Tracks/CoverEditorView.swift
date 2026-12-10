import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

/// Pending change to a cover while an editing sheet is open.
enum CoverChange {
    case none
    case set(UIImage)
    case remove
}

private struct CropCandidate: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// Cover preview with the three ways of choosing an image: Photos, Files, or removal.
/// A picked image goes through the square crop tool before it is applied.
struct CoverEditorView: View {
    let current: ArtworkSource
    var symbol = "music.note"
    var showsRemove = true
    @Binding var change: CoverChange

    @State private var photoItem: PhotosPickerItem?
    @State private var isFileImporterPresented = false
    @State private var cropCandidate: CropCandidate?

    var body: some View {
        VStack(spacing: AppSpacing.medium) {
            preview
                .frame(width: 160, height: 160)

            HStack(spacing: AppSpacing.small) {
                PhotosPicker(selection: $photoItem, matching: .images) {
                    chip("Photos", systemImage: "photo.on.rectangle")
                }
                Button {
                    isFileImporterPresented = true
                } label: {
                    chip("Files", systemImage: "folder")
                }
                if showsRemove, hasImage {
                    Button {
                        change = .remove
                    } label: {
                        chip("Remove", systemImage: "trash")
                    }
                }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: photoItem) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await prepareCrop(from: data)
                }
                photoItem = nil
            }
        }
        .fileImporter(isPresented: $isFileImporterPresented, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            let scoped = url.startAccessingSecurityScopedResource()
            defer { if scoped { url.stopAccessingSecurityScopedResource() } }
            guard let data = try? Data(contentsOf: url) else { return }
            Task { await prepareCrop(from: data) }
        }
        .fullScreenCover(item: $cropCandidate) { candidate in
            ImageCropView(
                image: candidate.image,
                onCancel: { cropCandidate = nil },
                onDone: { cropped in
                    change = .set(cropped)
                    cropCandidate = nil
                }
            )
        }
    }

    private var hasImage: Bool {
        switch change {
        case .set: true
        case .remove: false
        case .none: !current.resolvedPaths.isEmpty
        }
    }

    @ViewBuilder
    private var preview: some View {
        switch change {
        case .set(let image):
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .clipShape(RoundedRectangle(cornerRadius: AppSize.cardRadius, style: .continuous))
        case .remove:
            ArtworkView(source: .empty, size: 160, symbol: symbol)
        case .none:
            ArtworkView(source: current, size: 160, symbol: symbol)
        }
    }

    private func chip(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .appFont(.filter)
            .foregroundStyle(AppColors.textPrimary)
            .padding(.horizontal, 12)
            .frame(height: AppSize.filterHeight)
            .background(AppColors.elevated, in: Capsule())
            .frame(minHeight: AppSize.minTouch)
    }

    /// Limits the size and fixes the orientation before cropping.
    private func prepareCrop(from data: Data) async {
        guard let jpeg = await ArtworkService.normalizedJPEG(from: data, maxPixel: 2400),
              let image = UIImage(data: jpeg) else { return }
        cropCandidate = CropCandidate(image: image)
    }
}
