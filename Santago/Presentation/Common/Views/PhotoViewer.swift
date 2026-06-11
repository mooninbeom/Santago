import SwiftUI
import UIKit

struct AlbumPhotoViewer: View {
    let model: any AlbumImageLoading
    let localIdentifier: String
    let photoLocalIdentifiers: [String]
    let albumTitle: String
    let allowsHorizontalPaging: Bool
    let onSelectionChange: (String) -> Void
    let onClose: () -> Void
    private let isInteractiveDismissGestureEnabled = false

    @Environment(\.displayScale) private var displayScale
    @State private var selectedIndex: Int
    @State private var imageSlots: [String: PhotoViewerImageSlot] = [:]
    @State private var dismissDragTranslation: CGSize = .zero
    @State private var isCompletingDismiss = false

    init(
        model: any AlbumImageLoading,
        localIdentifier: String,
        photoLocalIdentifiers: [String],
        albumTitle: String,
        allowsHorizontalPaging: Bool = true,
        onSelectionChange: @escaping (String) -> Void = { _ in },
        onClose: @escaping () -> Void
    ) {
        self.model = model
        self.localIdentifier = localIdentifier
        let identifiers = photoLocalIdentifiers.isEmpty ? [localIdentifier] : photoLocalIdentifiers
        self.photoLocalIdentifiers = identifiers
        self.albumTitle = albumTitle
        self.allowsHorizontalPaging = allowsHorizontalPaging
        self.onSelectionChange = onSelectionChange
        self.onClose = onClose
        _selectedIndex = State(initialValue: identifiers.firstIndex(of: localIdentifier) ?? 0)
    }

    private var photoIndexText: String {
        "사진 \(selectedIndex + 1) / \(photoLocalIdentifiers.count)"
    }

    private var selectedIdentifier: String {
        guard photoLocalIdentifiers.indices.contains(selectedIndex) else {
            return localIdentifier
        }

        return photoLocalIdentifiers[selectedIndex]
    }

    private var dismissProgress: CGFloat {
        min(max(dismissDragTranslation.height / 280, 0), 1)
    }

    private var contentScale: CGFloat {
        1 - dismissProgress * 0.08
    }

    private var contentOffset: CGSize {
        CGSize(
            width: dismissDragTranslation.width * 0.32,
            height: dismissDragTranslation.height
        )
    }

    private var backgroundOpacity: Double {
        Double(max(0.14, 1 - dismissProgress * 0.86))
    }

    private var chromeOpacity: Double {
        Double(max(0, 1 - dismissProgress * 1.35))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black
                    .opacity(backgroundOpacity)
                    .ignoresSafeArea()

                photoContent(containerSize: proxy.size)
                    .scaleEffect(contentScale)
                    .offset(contentOffset)
            }
            .safeAreaInset(edge: .top) {
                topBar
                    .opacity(chromeOpacity)
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func photoContent(containerSize: CGSize) -> some View {
        if allowsHorizontalPaging {
            TabView(selection: $selectedIndex) {
                ForEach(Array(photoLocalIdentifiers.enumerated()), id: \.offset) { index, identifier in
                    ZoomablePhotoCanvas(
                        localIdentifier: identifier,
                        currentImage: displayImage(for: identifier),
                        isInteractiveDismissGestureEnabled: isInteractiveDismissGestureEnabled,
                        onDismissDragChanged: updateInteractiveDismiss,
                        onDismissDragEnded: finishInteractiveDismiss
                    )
                    .tag(index)
                    .onAppear {
                        seedCachedImages(for: identifier)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .ignoresSafeArea()
            .task(id: selectedIndex) {
                await loadSelectedImage(containerSize: containerSize)
            }
            .onAppear {
                seedVisibleCachedImages()
            }
            .onChange(of: selectedIndex) { _, _ in
                seedVisibleCachedImages()
                onSelectionChange(selectedIdentifier)
            }
        } else {
            ZoomablePhotoCanvas(
                localIdentifier: selectedIdentifier,
                currentImage: displayImage(for: selectedIdentifier),
                isInteractiveDismissGestureEnabled: isInteractiveDismissGestureEnabled,
                onDismissDragChanged: updateInteractiveDismiss,
                onDismissDragEnded: finishInteractiveDismiss
            )
            .ignoresSafeArea()
            .task(id: selectedIdentifier) {
                await loadSelectedImage(containerSize: containerSize)
            }
            .onAppear {
                seedCachedImages(for: selectedIdentifier)
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: 14) {
            Button {
                closeViewer()
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("사진 닫기")

            VStack(alignment: .leading, spacing: 2) {
                Text(albumTitle)
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(photoIndexText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.white.opacity(0.64))
            }

            Spacer()

            Spacer()
                .frame(width: 48, height: 48)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Color.black.opacity(0.88))
    }

    private func updateInteractiveDismiss(translation: CGSize) {
        guard isInteractiveDismissGestureEnabled, !isCompletingDismiss else {
            return
        }

        let verticalTranslation = max(0, translation.height)
        dismissDragTranslation = CGSize(
            width: verticalTranslation > 0 ? translation.width : 0,
            height: verticalTranslation
        )
    }

    private func finishInteractiveDismiss(translation: CGSize, velocity: CGPoint) {
        guard isInteractiveDismissGestureEnabled, !isCompletingDismiss else {
            return
        }

        let verticalTranslation = max(0, translation.height)
        let predictedVerticalTranslation = verticalTranslation + max(0, velocity.y) * 0.16
        let shouldDismiss = verticalTranslation > 170 || predictedVerticalTranslation > 285

        guard shouldDismiss else {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                dismissDragTranslation = .zero
            }
            return
        }

        isCompletingDismiss = true
        withAnimation(.easeOut(duration: 0.16)) {
            dismissDragTranslation = CGSize(
                width: translation.width,
                height: max(720, verticalTranslation + max(0, velocity.y) * 0.18)
            )
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            onClose()
        }
    }

    private func closeViewer() {
        guard !isCompletingDismiss else {
            return
        }

        isCompletingDismiss = true
        onClose()
    }

    private func displayImage(for localIdentifier: String) -> UIImage? {
        imageSlots[localIdentifier]?.displayImage
            ?? model.cachedFullImage(for: localIdentifier)
            ?? model.cachedPreviewImage(for: localIdentifier)
    }

    private func loadSelectedImage(containerSize: CGSize) async {
        let index = selectedIndex
        let identifier = selectedIdentifier

        seedCachedImages(for: identifier)
        await loadPreviewImageIfNeeded(for: identifier)

        try? await Task.sleep(nanoseconds: 180_000_000)
        guard !Task.isCancelled, selectedIndex == index else {
            return
        }

        await loadFullImageIfNeeded(for: identifier, containerSize: containerSize)
    }

    private func seedVisibleCachedImages() {
        for offset in -1...1 {
            let index = selectedIndex + offset
            guard photoLocalIdentifiers.indices.contains(index) else {
                continue
            }

            seedCachedImages(for: photoLocalIdentifiers[index])
        }
    }

    private func seedCachedImages(for localIdentifier: String) {
        updateImageSlot(for: localIdentifier) { slot in
            if slot.previewImage == nil {
                slot.previewImage = model.cachedPreviewImage(for: localIdentifier)
            }

            if slot.fullImage == nil {
                slot.fullImage = model.cachedFullImage(for: localIdentifier)
            }
        }
    }

    private func loadPreviewImageIfNeeded(for localIdentifier: String) async {
        let slot = imageSlots[localIdentifier]
        guard slot?.previewImage == nil, slot?.fullImage == nil else {
            return
        }

        let previewImage = await model.thumbnail(
            for: localIdentifier,
            targetSize: CGSize(width: 512, height: 512)
        )

        if let previewImage {
            updateImageSlot(for: localIdentifier) { slot in
                slot.previewImage = previewImage
            }
        }
    }

    private func loadFullImageIfNeeded(for localIdentifier: String, containerSize: CGSize) async {
        if let cachedImage = model.cachedFullImage(for: localIdentifier) {
            updateImageSlot(for: localIdentifier) { slot in
                slot.fullImage = cachedImage
                slot.isLoadingFullImage = false
            }
            return
        }

        let slot = imageSlots[localIdentifier]
        guard slot?.fullImage == nil, slot?.isLoadingFullImage != true else {
            return
        }

        updateImageSlot(for: localIdentifier) { slot in
            slot.isLoadingFullImage = true
        }

        let targetSize = CGSize(
            width: max(containerSize.width * displayScale, 1200),
            height: max(containerSize.height * displayScale, 1200)
        )

        let fullImage = await model.fullImage(for: localIdentifier, targetSize: targetSize)
        updateImageSlot(for: localIdentifier) { slot in
            slot.fullImage = fullImage
            slot.isLoadingFullImage = false
        }
    }

    private func updateImageSlot(
        for localIdentifier: String,
        _ mutate: (inout PhotoViewerImageSlot) -> Void
    ) {
        var slot = imageSlots[localIdentifier] ?? PhotoViewerImageSlot()
        mutate(&slot)
        imageSlots[localIdentifier] = slot
    }
}

private struct ZoomablePhotoCanvas: View {
    let localIdentifier: String
    let currentImage: UIImage?
    let isInteractiveDismissGestureEnabled: Bool
    let onDismissDragChanged: (CGSize) -> Void
    let onDismissDragEnded: (CGSize, CGPoint) -> Void

    var body: some View {
        ZStack {
            if let currentImage {
                ZoomableImageScrollView(
                    localIdentifier: localIdentifier,
                    image: currentImage,
                    isInteractiveDismissGestureEnabled: isInteractiveDismissGestureEnabled,
                    onDismissDragChanged: onDismissDragChanged,
                    onDismissDragEnded: onDismissDragEnded
                )
            } else {
                PhotoViewerPage(
                    image: nil,
                    isInteractiveDismissGestureEnabled: isInteractiveDismissGestureEnabled,
                    onDismissDragChanged: onDismissDragChanged,
                    onDismissDragEnded: onDismissDragEnded
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
    }
}

private struct ZoomableImageScrollView: UIViewRepresentable {
    let localIdentifier: String
    let image: UIImage
    let isInteractiveDismissGestureEnabled: Bool
    let onDismissDragChanged: (CGSize) -> Void
    let onDismissDragEnded: (CGSize, CGPoint) -> Void

    func makeUIView(context: Context) -> PhotoZoomScrollView {
        let scrollView = PhotoZoomScrollView()
        scrollView.isInteractiveDismissGestureEnabled = isInteractiveDismissGestureEnabled
        scrollView.onDismissDragChanged = onDismissDragChanged
        scrollView.onDismissDragEnded = onDismissDragEnded
        return scrollView
    }

    func updateUIView(_ scrollView: PhotoZoomScrollView, context: Context) {
        scrollView.isInteractiveDismissGestureEnabled = isInteractiveDismissGestureEnabled
        scrollView.onDismissDragChanged = onDismissDragChanged
        scrollView.onDismissDragEnded = onDismissDragEnded
        scrollView.setImage(image, localIdentifier: localIdentifier)
    }
}

private struct PhotoViewerPage: View {
    let image: UIImage?
    let isInteractiveDismissGestureEnabled: Bool
    let onDismissDragChanged: (CGSize) -> Void
    let onDismissDragEnded: (CGSize, CGPoint) -> Void

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
            } else {
                PhotoViewerPlaceholder(isLoading: true)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .simultaneousGesture(
            DragGesture(minimumDistance: 36)
                .onChanged { value in
                    guard isInteractiveDismissGestureEnabled else {
                        return
                    }

                    guard value.translation.height > 0,
                          value.translation.height > abs(value.translation.width) * 1.1 else {
                        return
                    }

                    onDismissDragChanged(value.translation)
                }
                .onEnded { value in
                    guard isInteractiveDismissGestureEnabled else {
                        return
                    }

                    guard value.translation.height > 0,
                          value.translation.height > abs(value.translation.width) * 1.1 else {
                        onDismissDragEnded(.zero, .zero)
                        return
                    }

                    onDismissDragEnded(
                        value.translation,
                        CGPoint(
                            x: (value.predictedEndTranslation.width - value.translation.width) / 0.2,
                            y: (value.predictedEndTranslation.height - value.translation.height) / 0.2
                        )
                    )
                }
        )
    }
}

@MainActor
private final class PhotoZoomScrollView: UIScrollView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    private let imageView = UIImageView()
    private var localIdentifier: String?
    private var imageIdentifier: ObjectIdentifier?
    private var lastBoundsSize: CGSize = .zero
    private var didConfigureInitialZoom = false
    var isInteractiveDismissGestureEnabled = false
    var onDismissDragChanged: (CGSize) -> Void = { _ in }
    var onDismissDragEnded: (CGSize, CGPoint) -> Void = { _, _ in }
    private lazy var dismissPanRecognizer: UIPanGestureRecognizer = {
        let recognizer = UIPanGestureRecognizer(target: self, action: #selector(handleDismissPan(_:)))
        recognizer.delegate = self
        return recognizer
    }()

    override init(frame: CGRect) {
        super.init(frame: frame)
        configure()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    override func layoutSubviews() {
        super.layoutSubviews()

        guard imageView.image != nil, !bounds.size.isEmpty else {
            return
        }

        if !didConfigureInitialZoom || lastBoundsSize != bounds.size {
            configureZoomScales(resetZoom: !didConfigureInitialZoom)
            lastBoundsSize = bounds.size
        }

        centerImage()
    }

    func setImage(_ image: UIImage, localIdentifier: String) {
        let identifier = ObjectIdentifier(image)
        guard identifier != imageIdentifier || localIdentifier != self.localIdentifier else {
            return
        }

        self.localIdentifier = localIdentifier
        imageIdentifier = identifier
        resetZoomStateForNextImage()
        imageView.image = image
        imageView.frame = CGRect(origin: .zero, size: image.size)
        contentSize = image.size
        didConfigureInitialZoom = false
        lastBoundsSize = .zero
        setNeedsLayout()
        layoutIfNeeded()
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? {
        imageView
    }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centerImage()
    }

    func scrollViewDidEndZooming(_ scrollView: UIScrollView, with view: UIView?, atScale scale: CGFloat) {
        centerImage()
    }

    override func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === dismissPanRecognizer {
            guard isInteractiveDismissGestureEnabled else {
                return false
            }

            let velocity = dismissPanRecognizer.velocity(in: self)
            return isAtBaseZoom
                && velocity.y > 0
                && abs(velocity.y) > abs(velocity.x) * 1.1
        }

        guard gestureRecognizer === panGestureRecognizer else {
            return true
        }

        let velocity = panGestureRecognizer.velocity(in: self)
        let isHorizontalSwipe = abs(velocity.x) > abs(velocity.y) * 1.1
        let isDownwardDismissSwipe = velocity.y > 0 && abs(velocity.y) > abs(velocity.x) * 1.1

        if isAtBaseZoom, isHorizontalSwipe || (isInteractiveDismissGestureEnabled && isDownwardDismissSwipe) {
            return false
        }

        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard isInteractiveDismissGestureEnabled else {
            return false
        }

        return (gestureRecognizer === dismissPanRecognizer || otherGestureRecognizer === dismissPanRecognizer) && isAtBaseZoom
    }

    private func configure() {
        backgroundColor = .clear
        delegate = self
        bounces = true
        bouncesZoom = true
        alwaysBounceVertical = false
        alwaysBounceHorizontal = false
        showsVerticalScrollIndicator = false
        showsHorizontalScrollIndicator = false
        contentInsetAdjustmentBehavior = .never
        decelerationRate = .fast
        delaysContentTouches = false
        canCancelContentTouches = true
        panGestureRecognizer.delegate = self

        imageView.backgroundColor = .clear
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = false
        addSubview(imageView)

        let doubleTapRecognizer = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        doubleTapRecognizer.numberOfTapsRequired = 2
        addGestureRecognizer(doubleTapRecognizer)
        addGestureRecognizer(dismissPanRecognizer)
    }

    private var isAtBaseZoom: Bool {
        zoomScale <= minimumZoomScale * 1.01
    }

    private func resetZoomStateForNextImage() {
        minimumZoomScale = 1
        maximumZoomScale = 1
        zoomScale = 1
        contentOffset = .zero
        contentInset = .zero
        imageView.transform = .identity
        imageView.alpha = 1
    }

    private func configureZoomScales(resetZoom: Bool) {
        guard let image = imageView.image, image.size.width > 0, image.size.height > 0 else {
            return
        }

        let widthScale = bounds.width / image.size.width
        let heightScale = bounds.height / image.size.height
        let nextMinimumZoomScale = max(min(widthScale, heightScale), 0.0001)
        let previousMinimumZoomScale = max(minimumZoomScale, 0.0001)
        let relativeZoomScale = zoomScale / previousMinimumZoomScale

        minimumZoomScale = nextMinimumZoomScale
        maximumZoomScale = max(nextMinimumZoomScale * 6, nextMinimumZoomScale + 0.01)

        if resetZoom {
            setZoomScale(nextMinimumZoomScale, animated: false)
        } else {
            let nextZoomScale = min(max(nextMinimumZoomScale * relativeZoomScale, minimumZoomScale), maximumZoomScale)
            setZoomScale(nextZoomScale, animated: false)
        }

        didConfigureInitialZoom = true
    }

    private func centerImage() {
        let horizontalInset = max((bounds.width - contentSize.width) * 0.5, 0)
        let verticalInset = max((bounds.height - contentSize.height) * 0.5, 0)
        contentInset = UIEdgeInsets(
            top: verticalInset,
            left: horizontalInset,
            bottom: verticalInset,
            right: horizontalInset
        )
    }

    @objc private func handleDoubleTap(_ recognizer: UITapGestureRecognizer) {
        guard imageView.image != nil else {
            return
        }

        if zoomScale > minimumZoomScale * 1.18 {
            setZoomScale(minimumZoomScale, animated: true)
            return
        }

        let targetScale = min(maximumZoomScale, minimumZoomScale * 2.8)
        let tapPoint = recognizer.location(in: imageView)
        let zoomSize = CGSize(
            width: bounds.width / targetScale,
            height: bounds.height / targetScale
        )
        let zoomOrigin = CGPoint(
            x: tapPoint.x - zoomSize.width * 0.5,
            y: tapPoint.y - zoomSize.height * 0.5
        )
        zoom(to: CGRect(origin: zoomOrigin, size: zoomSize), animated: true)
    }

    @objc private func handleDismissPan(_ recognizer: UIPanGestureRecognizer) {
        guard isInteractiveDismissGestureEnabled else {
            return
        }

        guard isAtBaseZoom else {
            onDismissDragEnded(.zero, .zero)
            return
        }

        let translation = recognizer.translation(in: self)
        let velocity = recognizer.velocity(in: self)
        let translationSize = CGSize(width: translation.x, height: translation.y)

        switch recognizer.state {
        case .began, .changed:
            onDismissDragChanged(translationSize)
        case .ended:
            onDismissDragEnded(translationSize, velocity)
        case .cancelled, .failed:
            onDismissDragEnded(.zero, .zero)
        default:
            break
        }
    }
}

private extension CGSize {
    var isEmpty: Bool {
        width <= 0 || height <= 0
    }
}

private struct PhotoViewerImageSlot {
    var previewImage: UIImage?
    var fullImage: UIImage?
    var isLoadingFullImage = false

    var displayImage: UIImage? {
        fullImage ?? previewImage
    }
}

private struct PhotoViewerPlaceholder: View {
    let isLoading: Bool

    var body: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(.white.opacity(0.08))
                    .frame(width: 156, height: 156)

                if isLoading {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: "photo")
                        .font(.system(size: 42, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.76))
                }
            }

            Text(isLoading ? "사진을 준비하는 중이에요" : "사진을 다시 불러와 주세요")
                .font(.callout.weight(.semibold))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct AlbumPhotoViewerPreview: View {
    var body: some View {
        let localIdentifier = SantagoPreviewFixtures.record.photoLocalIdentifiers[0]

        AlbumPhotoViewer(
            model: SantagoPreviewFixtures.model(),
            localIdentifier: localIdentifier,
            photoLocalIdentifiers: SantagoPreviewFixtures.record.photoLocalIdentifiers,
            albumTitle: SantagoPreviewFixtures.record.mountain.albumDisplayName
        ) {}
    }
}

#Preview("Album Photo Viewer") {
    AlbumPhotoViewerPreview()
}
