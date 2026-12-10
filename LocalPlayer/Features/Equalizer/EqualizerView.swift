import SwiftUI

/// Ten-band equalizer with draggable controls over a blue area and a subwoofer slider.
struct EqualizerView: View {
    @Environment(AppServices.self) private var services
    @State private var isNaming = false
    @State private var presetName = ""

    var body: some View {
        @Bindable var equalizer = services.player.equalizer
        VStack(spacing: AppSpacing.xLarge) {
            Toggle("Equalizer", isOn: $equalizer.settings.isEnabled)
                .appFont(.trackTitle)
                .tint(AppColors.accent)

            presetRow

            VStack(spacing: AppSpacing.xLarge) {
                EqualizerGraph(gains: $equalizer.settings.gains)

                VStack(spacing: AppSpacing.small) {
                    HStack {
                        Text("Subwoofer")
                        Spacer()
                        Text(Double(equalizer.settings.subwoofer), format: .percent.precision(.fractionLength(0)))
                            .fontWeight(.bold)
                            .monospacedDigit()
                    }
                    .appFont(.body)
                    Slider(value: $equalizer.settings.subwoofer, in: 0...1) { Text("Subwoofer") }
                        .tint(AppColors.accent)
                    HStack {
                        Text("Soft")
                        Spacer()
                        Text("Intense")
                    }
                    .appFont(.time)
                    .foregroundStyle(AppColors.textTertiary)
                }
            }
            .disabled(!equalizer.settings.isEnabled)
            .opacity(equalizer.settings.isEnabled ? 1 : 0.4)

            Button("Reset") { equalizer.reset() }
                .appFont(.itemTitle, weight: .semibold)
                .foregroundStyle(AppColors.accentLight)
                .disabled(equalizer.settings.isFlat)
            Spacer(minLength: 0)
        }
        .foregroundStyle(AppColors.textPrimary)
        .padding(AppSpacing.large)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColors.backgroundSecondary)
        .alert("Save preset", isPresented: $isNaming) {
            TextField("Preset name", text: $presetName)
            Button("Save") { equalizer.savePreset(named: presetName) }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var presetRow: some View {
        let equalizer = services.player.equalizer
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: AppSpacing.small) {
                Button {
                    presetName = ""
                    isNaming = true
                } label: {
                    Image(systemName: "plus")
                        .frame(width: AppSize.filterHeight, height: AppSize.filterHeight)
                        .background(AppColors.elevated, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Save preset")

                // The user's own presets go first, next to the button that creates them.
                ForEach(equalizer.customPresets) { preset in
                    chip(preset, title: Text(verbatim: preset.name))
                        .contextMenu {
                            Button("Delete", systemImage: "trash", role: .destructive) { equalizer.deletePreset(preset) }
                        }
                }
                ForEach(EqualizerPreset.builtIn) { preset in
                    chip(preset, title: Text(LocalizedStringKey(preset.name)))
                }
            }
        }
    }

    private func chip(_ preset: EqualizerPreset, title: Text) -> some View {
        let isSelected = services.player.equalizer.isSelected(preset)
        return Button { services.player.equalizer.apply(preset) } label: {
            title
                .appFont(.filter)
                .padding(.horizontal, AppSpacing.medium)
                .frame(height: AppSize.filterHeight)
                .background(isSelected ? AppColors.accent : AppColors.elevated, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct EqualizerGraph: View {
    @Binding var gains: [Float]
    /// Band held by the finger. It stays fixed until release so a sideways slip never moves the neighbour.
    @State private var activeBand: Int?

    private let labels = ["32", "64", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
    private let gridValues: [Float] = [12, 6, 0, -6, -12]
    private let inset: CGFloat = 16
    private let height: CGFloat = 260
    private let knob: CGFloat = 24

    var body: some View {
        VStack(spacing: AppSpacing.small) {
            GeometryReader { proxy in
                let column = proxy.size.width / CGFloat(gains.count)
                let points = gains.indices.map {
                    CGPoint(x: column * (CGFloat($0) + 0.5), y: y(of: gains[$0]))
                }
                ZStack(alignment: .topLeading) {
                    ForEach(gridValues, id: \.self) { value in
                        Rectangle()
                            .fill(value == 0 ? AppColors.textTertiary : AppColors.elevated)
                            .frame(width: proxy.size.width, height: 1)
                            .offset(y: y(of: value))
                    }

                    // Blue area between the zero line and the controls. It shows the shape without drawing a line.
                    Path { path in
                        guard let first = points.first, let last = points.last else { return }
                        path.move(to: CGPoint(x: first.x, y: y(of: 0)))
                        points.forEach { path.addLine(to: $0) }
                        path.addLine(to: CGPoint(x: last.x, y: y(of: 0)))
                    }
                    .fill(AppColors.accent.opacity(0.18))

                    ForEach(gains.indices, id: \.self) { index in
                        let isActive = activeBand == index
                        Circle()
                            .fill(AppColors.accent)
                            .overlay(Circle().stroke(AppColors.textPrimary, lineWidth: 2.5))
                            .frame(width: knob, height: knob)
                            .scaleEffect(isActive ? 1.25 : 1)
                            .position(points[index])
                            .accessibilityElement()
                            .accessibilityLabel(Text(verbatim: "\(labels[index]) Hz"))
                            .accessibilityValue(Text(verbatim: "\(Int(gains[index])) dB"))
                            .accessibilityAdjustableAction { direction in
                                set(gains[index] + (direction == .increment ? 1 : -1), at: index)
                            }

                        if isActive {
                            Text(verbatim: gainLabel(gains[index]))
                                .appFont(.time)
                                .fontWeight(.bold)
                                .monospacedDigit()
                                .padding(.horizontal, AppSpacing.small)
                                .padding(.vertical, AppSpacing.tiny)
                                .background(AppColors.elevated, in: Capsule())
                                .fixedSize()
                                .position(x: points[index].x, y: max(points[index].y - knob * 1.4, 10))
                                .accessibilityHidden(true)
                        }
                    }
                }
                .animation(.easeOut(duration: 0.12), value: activeBand)
                .contentShape(Rectangle())
                .highPriorityGesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // The band is chosen where the touch starts, not where the finger is now.
                        let index = activeBand ?? min(max(Int(value.startLocation.x / column), 0), gains.count - 1)
                        activeBand = index
                        let fraction = (value.location.y - inset) / (height - inset * 2)
                        set(EqualizerSettings.maxGain * Float(1 - fraction * 2), at: index)
                    }
                    .onEnded { _ in activeBand = nil })
            }
            .frame(height: height)

            HStack(spacing: 0) {
                ForEach(labels, id: \.self) {
                    Text(verbatim: $0)
                        .appFont(.tabLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(maxWidth: .infinity)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func y(of gain: Float) -> CGFloat {
        inset + (height - inset * 2) * CGFloat((EqualizerSettings.maxGain - gain) / (EqualizerSettings.maxGain * 2))
    }

    private func gainLabel(_ gain: Float) -> String {
        gain > 0 ? "+\(Int(gain)) dB" : "\(Int(gain)) dB"
    }

    /// Whole decibels within the range.
    private func set(_ gain: Float, at index: Int) {
        gains[index] = min(max(gain.rounded(), -EqualizerSettings.maxGain), EqualizerSettings.maxGain)
    }
}
