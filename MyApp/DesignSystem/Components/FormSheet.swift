import SwiftUI

/// Navigation container shared by every editing sheet: title, Cancel and a confirm button.
struct FormSheet<Content: View>: View {
    let title: LocalizedStringKey
    var confirmTitle: LocalizedStringKey = "Save"
    var canConfirm = true
    /// When nil the sheet only shows a "Done" button.
    var onConfirm: (() -> Void)?
    @ViewBuilder var content: () -> Content

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            content()
                .scrollContentBackground(.hidden)
                .background(AppColors.backgroundSecondary)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    if let onConfirm {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { dismiss() }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button(confirmTitle) {
                                onConfirm()
                                dismiss()
                            }
                            .fontWeight(.semibold)
                            .disabled(!canConfirm)
                        }
                    } else {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { dismiss() }
                                .fontWeight(.semibold)
                        }
                    }
                }
        }
    }
}

extension View {
    /// Standard look of rows inside dark forms and lists.
    func cardRow() -> some View {
        listRowBackground(AppColors.card)
    }
}
