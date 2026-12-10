import SwiftUI
import UniformTypeIdentifiers

/// Presents the native file picker for songs or folders and starts the import.
/// Files are picked with `fileImporter`, which also gives access to iCloud Drive and other providers.
private struct ImportFlow: ViewModifier {
    @Environment(AppServices.self) private var services
    @Environment(AppUIState.self) private var ui
    @State private var isPickerPresented = false

    private var contentTypes: [UTType] {
        ui.importMode == .folder ? [.folder] : AudioFileSupport.pickerContentTypes
    }

    func body(content: Content) -> some View {
        content
            .onChange(of: ui.importMode) { _, mode in
                isPickerPresented = mode != nil
            }
            .onChange(of: isPickerPresented) { _, presented in
                if !presented { ui.importMode = nil }
            }
            .fileImporter(
                isPresented: $isPickerPresented,
                allowedContentTypes: contentTypes,
                allowsMultipleSelection: true
            ) { result in
                if case .success(let urls) = result {
                    services.importer.startImport(urls: urls)
                }
            }
    }
}

extension View {
    func importFlow() -> some View {
        modifier(ImportFlow())
    }
}

/// Floating card with import progress, cancel and the final summary.
struct ImportOverlay: View {
    @Environment(AppServices.self) private var services

    var body: some View {
        let session = services.importer.session
        Group {
            if session.isRunning || session.isFinished {
                ImportProgressView(
                    session: session,
                    onCancel: { services.importer.cancel() },
                    onDismiss: { services.importer.dismissSummary() }
                )
                .padding(.top, 8)
                .shadow(color: .black.opacity(0.4), radius: 12, y: 4)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(AppTheme.animation, value: session.isRunning || session.isFinished)
    }
}

/// Short confirmation message shown above the mini player.
struct ToastView: View {
    @Environment(AppUIState.self) private var ui

    var body: some View {
        Group {
            if let message = ui.toast {
                Text(verbatim: message)
                    .appFont(.secondary, weight: .semibold)
                    .foregroundStyle(AppColors.textPrimary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(AppColors.elevated, in: Capsule())
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(AppTheme.animation, value: ui.toast)
        .allowsHitTesting(false)
    }
}
