import SwiftUI

/// Interactive progress bar. While dragging, `scrubFraction` holds the finger position
/// so the parent can show the time being previewed; `onCommit` fires on release.
struct PlaybackSlider: View {
    /// Playback progress in 0...1.
    let progress: Double
    @Binding var scrubFraction: Double?
    let onCommit: (Double) -> Void

    private let trackHeight: CGFloat = 4

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let fraction = min(max(scrubFraction ?? progress, 0), 1)
            let isScrubbing = scrubFraction != nil
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColors.elevated)
                    .frame(height: trackHeight)
                Capsule()
                    .fill(isScrubbing ? AppColors.accentLight : AppColors.accent)
                    .frame(width: max(width * fraction, 0), height: trackHeight)
                Circle()
                    .fill(Color.white)
                    .frame(width: isScrubbing ? 16 : 12, height: isScrubbing ? 16 : 12)
                    .offset(x: width * fraction - (isScrubbing ? 8 : 6))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        scrubFraction = min(max(value.location.x / max(width, 1), 0), 1)
                    }
                    .onEnded { value in
                        let final = min(max(value.location.x / max(width, 1), 0), 1)
                        onCommit(final)
                        scrubFraction = nil
                    }
            )
        }
        .frame(height: 28)
        .animation(.easeOut(duration: 0.12), value: scrubFraction != nil)
        .accessibilityElement()
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(Int(progress * 100)) percent")
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: onCommit(min(progress + 0.05, 1))
            case .decrement: onCommit(max(progress - 0.05, 0))
            @unknown default: break
            }
        }
    }
}
