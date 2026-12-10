import SwiftUI

/// Basic square crop: drag to position, pinch to zoom.
struct ImageCropView: View {
    let image: UIImage
    let onCancel: () -> Void
    let onDone: (UIImage) -> Void

    @State private var zoom: CGFloat = 1
    @State private var baseZoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    private let maxZoom: CGFloat = 6

    var body: some View {
        GeometryReader { proxy in
            let side = min(proxy.size.width - 32, 380)
            let fit = side / max(min(image.size.width, image.size.height), 1)

            ZStack {
                Color.black.ignoresSafeArea()

                Image(uiImage: image)
                    .resizable()
                    .frame(width: image.size.width * fit * zoom, height: image.size.height * fit * zoom)
                    .offset(offset)

                Rectangle()
                    .fill(Color.black.opacity(0.55))
                    .mask {
                        Rectangle()
                            .overlay { Rectangle().frame(width: side, height: side).blendMode(.destinationOut) }
                            .compositingGroup()
                    }
                    .allowsHitTesting(false)
                    .ignoresSafeArea()

                Rectangle()
                    .strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
                    .frame(width: side, height: side)
                    .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { value in
                        offset = clamped(
                            CGSize(width: baseOffset.width + value.translation.width,
                                   height: baseOffset.height + value.translation.height),
                            zoom: zoom, side: side, fit: fit
                        )
                    }
                    .onEnded { _ in baseOffset = offset }
                    .simultaneously(with:
                        MagnifyGesture()
                            .onChanged { value in
                                zoom = min(max(baseZoom * value.magnification, 1), maxZoom)
                                offset = clamped(offset, zoom: zoom, side: side, fit: fit)
                            }
                            .onEnded { _ in
                                baseZoom = zoom
                                baseOffset = offset
                            }
                    )
            )
            .overlay(alignment: .top) {
                HStack {
                    Button("Cancel", action: onCancel)
                    Spacer()
                    Button("Choose") { onDone(crop(side: side, fit: fit)) }
                        .fontWeight(.semibold)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, AppSpacing.margin)
                .padding(.top, AppSpacing.small)
                .frame(minHeight: AppSize.minTouch)
            }
        }
    }

    /// Keeps the image covering the whole crop square.
    private func clamped(_ value: CGSize, zoom: CGFloat, side: CGFloat, fit: CGFloat) -> CGSize {
        let maxX = max((image.size.width * fit * zoom - side) / 2, 0)
        let maxY = max((image.size.height * fit * zoom - side) / 2, 0)
        return CGSize(
            width: min(max(value.width, -maxX), maxX),
            height: min(max(value.height, -maxY), maxY)
        )
    }

    /// Cuts the visible square out of the original pixels.
    private func crop(side: CGFloat, fit: CGFloat) -> UIImage {
        let scale = fit * zoom
        let width = image.size.width
        let height = image.size.height
        let rect = CGRect(
            x: width / 2 - (side / 2 + offset.width) / scale,
            y: height / 2 - (side / 2 + offset.height) / scale,
            width: side / scale,
            height: side / scale
        )
        .intersection(CGRect(x: 0, y: 0, width: width, height: height))

        let pixelRect = CGRect(
            x: rect.minX * image.scale, y: rect.minY * image.scale,
            width: rect.width * image.scale, height: rect.height * image.scale
        )
        guard let cgImage = image.cgImage?.cropping(to: pixelRect) else { return image }
        return UIImage(cgImage: cgImage, scale: 1, orientation: .up)
    }
}
