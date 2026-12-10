import SwiftUI
import AVKit
import MediaPlayer

/// AirPlay / Bluetooth output picker provided by iOS.
struct RoutePickerButton: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = UIColor(AppColors.textSecondary)
        picker.activeTintColor = UIColor(AppColors.accent)
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {}
}

/// System volume slider (follows the hardware volume buttons).
struct SystemVolumeView: UIViewRepresentable {
    func makeUIView(context: Context) -> MPVolumeView {
        let view = MPVolumeView(frame: .zero)
        view.tintColor = UIColor(AppColors.accent)
        return view
    }

    func updateUIView(_ uiView: MPVolumeView, context: Context) {}
}
