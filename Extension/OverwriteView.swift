import SwiftUI
import UniformTypeIdentifiers

/// The extension's single screen. Photos supplies the Cancel / Done bar
/// above it; this fills the rest, styled after Photos' own editor.
struct OverwriteView: View {
    @ObservedObject var model: OverwriteModel
    @State var isComparing = false
    /// Lets tests show the held state without a finger.
    var isPeeking = false
    @State private var split: CGFloat = 0.5
    @Environment(\.verticalSizeClass) private var verticalSizeClass

    /// On an iPhone held sideways Photos lays its bar out differently, with
    /// insets this view can't see, so the compare button moves down beside
    /// the sources instead of guessing.
    private var compareSitsInPhotosBar: Bool { verticalSizeClass != .compact }

    private var canCompare: Bool {
        model.currentImage != nil && model.replacementPreview != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            canvas
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

            caption
                .padding(.horizontal, 24)
                .padding(.bottom, 16)

            SourceBar(model: model)
                .frame(maxWidth: .infinity)
                .overlay(alignment: .trailing) {
                    if !compareSitsInPhotosBar { compareButton }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.editorBackground.ignoresSafeArea())
        .overlay(alignment: .topTrailing) {
            // Photos' Cancel / Done bar floats above this view and lets
            // touches through, so the button can sit in it, just left of Done.
            if compareSitsInPhotosBar {
                compareButton
                    .padding(.trailing, model.barButtonInset + 44 + 12)
                    .offset(y: -(32 + 22))
            }
        }
        .onChange(of: canCompare) { _, available in
            if !available { isComparing = false }
        }
    }

    // MARK: Compare

    private var compareButton: some View {
        Button {
            withAnimation(.snappy(duration: 0.25)) {
                isComparing.toggle()
                split = 0.5
            }
        } label: {
            Image(systemName: "square.split.2x1")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(isComparing ? Color.black : Color.primary)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .floatingGlass(in: Circle(), tint: isComparing ? .yellow : nil)
        .disabled(!canCompare)
        .opacity(canCompare ? 1 : 0.4)
        .accessibilityLabel("Compare")
        .accessibilityHint("Shows a line you can drag between the original and the replacement.")
        .accessibilityAddTraits(isComparing ? .isSelected : [])
    }

    // MARK: Canvas

    @ViewBuilder
    private var canvas: some View {
        ZStack {
            if let after = model.replacementPreview {
                PreviewCanvas(
                    before: model.currentImage, after: after,
                    isComparing: isComparing, split: $split, isPeeking: isPeeking)
            } else if let current = model.currentImage {
                // Nothing chosen yet: the photo, greyed out, asking for its replacement.
                Image(uiImage: current)
                    .resizable()
                    .scaledToFit()
                    .overlay(Color.black.opacity(0.55))
                    .overlay {
                        if !model.isLoading {
                            VStack(spacing: 10) {
                                Image(systemName: "photo.badge.plus")
                                    .font(.system(size: 34, weight: .regular))
                                Text("Choose an image to replace this photo")
                                    .font(.headline)
                                    .multilineTextAlignment(.center)
                                    .minimumScaleFactor(0.6)
                            }
                            .foregroundStyle(.white)
                            .padding(12)
                        }
                    }
                    .accessibilityElement(children: .combine)
            }
            if model.isLoading {
                ProgressView()
                    .controlSize(.large)
                    .tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: Caption

    private var caption: some View {
        Group {
            if let message = model.errorMessage {
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
            } else if model.replacement == nil {
                Text("The original is kept. You can revert anytime.")
            } else if isComparing {
                Text("Drag the line to compare with the original.")
            } else {
                Text("Touch and hold to see the original.")
            }
        }
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Preview

/// The replacement at its own shape, with the original stretched over the
/// same frame so the two line up: shown whole while the image is held, or on
/// one side of a draggable line when comparing.
private struct PreviewCanvas: View {
    let before: UIImage?
    let after: UIImage
    let isComparing: Bool
    @Binding var split: CGFloat
    /// Lets tests show the held state without a finger.
    var isPeeking = false
    @GestureState private var isHeld = false

    private var showsOriginal: Bool { !isComparing && (isHeld || isPeeking) }

    var body: some View {
        Image(uiImage: after)
            .resizable()
            .scaledToFit()
            .overlay {
                if let before {
                    GeometryReader { proxy in
                        let size = proxy.size
                        let x = size.width * split
                        ZStack {
                            if isComparing {
                                stretched(before, to: size)
                                    .mask(alignment: .leading) {
                                        Rectangle().frame(width: max(x, 0))
                                    }
                                divider(height: size.height)
                                    .position(x: x, y: size.height / 2)
                            } else if showsOriginal {
                                stretched(before, to: size)
                            }
                        }
                        .frame(width: size.width, height: size.height)
                        .contentShape(Rectangle())
                        .gesture(touch(width: size.width))
                    }
                }
            }
            .overlay(alignment: .top) {
                if showsOriginal { OriginalBadge() }
            }
            .accessibilityElement()
            .accessibilityLabel(isComparing ? "Comparison with the original" : "Replacement image")
            .accessibilityValue(isComparing ? Text("\(Int((split * 100).rounded())) percent original") : Text(verbatim: ""))
            .accessibilityAdjustableAction { direction in
                guard isComparing else { return }
                switch direction {
                case .increment: split = min(split + 0.1, 1)
                case .decrement: split = max(split - 0.1, 0)
                @unknown default: break
                }
            }
    }

    private func stretched(_ image: UIImage, to size: CGSize) -> some View {
        Image(uiImage: image)
            .resizable()
            .frame(width: size.width, height: size.height)
    }

    private func divider(height: CGFloat) -> some View {
        Rectangle()
            .fill(.white)
            .frame(width: 2, height: height)
            .overlay {
                Image(systemName: "chevron.left.chevron.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
                    .frame(width: 32, height: 32)
                    .background(.white, in: Circle())
            }
            .shadow(color: .black.opacity(0.35), radius: 2)
    }

    /// One gesture for both modes: it moves the line when comparing, and
    /// otherwise shows the original for as long as the finger stays down.
    private func touch(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($isHeld) { _, held, _ in held = true }
            .onChanged { value in
                guard isComparing, width > 0 else { return }
                split = min(max(value.location.x / width, 0), 1)
            }
    }
}

private struct OriginalBadge: View {
    var body: some View {
        Text("Original")
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(.black.opacity(0.55), in: Capsule())
            .padding(8)
            .accessibilityHidden(true)
    }
}

// MARK: - Sources

/// One floating bar holding the three places an image can come from, in the
/// manner of the tool bar at the bottom of Photos' editor.
private struct SourceBar: View {
    @ObservedObject var model: OverwriteModel
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        // Full labels where they fit; icons alone on narrow widths such as
        // iPad Slide Over or the smallest iPhones at large text sizes.
        ViewThatFits(in: .horizontal) {
            row(compact: false)
            row(compact: true)
        }
        .disabled(model.isLoading)
    }

    private func row(compact: Bool) -> some View {
        HStack(spacing: 0) {
            item("Library", symbol: "photo.on.rectangle", compact: compact, action: model.onChooseFromLibrary)
            item("Files", symbol: "folder", compact: compact, action: model.onChooseFromFiles)
            pasteButton(compact: compact)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        // The glass sits behind the row rather than around it: iOS refuses a
        // paste from a paste control that is drawn inside an effect layer.
        .background {
            Color.clear.glassEffect(.regular, in: Capsule())
        }
    }

    /// The system paste control: it reads the clipboard without the "Allow
    /// Paste" prompt, and disables itself when the clipboard holds no image.
    private func pasteButton(compact: Bool) -> some View {
        PasteControl(compact: compact) { providers in
            guard let provider = providers.first else { return }
            model.load(from: provider, source: "paste")
        }
        // The control fixes its colours when created, so make a new one
        // when the appearance switches between light and dark.
        .id(colorScheme)
        .fixedSize()
        .padding(.horizontal, 4)
    }

    private func item(
        _ title: LocalizedStringKey, symbol: String, compact: Bool, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Group {
                if compact {
                    Label(title, systemImage: symbol).labelStyle(.iconOnly)
                } else {
                    Label(title, systemImage: symbol)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .font(.body.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 14)
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

/// UIKit's paste control, coloured to sit in the bar like its neighbours.
/// The system draws it and insists on an opaque background, so that is
/// matched to the bar's glass rather than left clear.
private struct PasteControl: UIViewRepresentable {
    let compact: Bool
    let onPaste: ([NSItemProvider]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPaste: onPaste) }

    func makeUIView(context: Context) -> UIPasteControl {
        let configuration = UIPasteControl.Configuration()
        configuration.displayMode = compact ? .iconOnly : .iconAndLabel
        configuration.cornerStyle = .capsule
        configuration.baseBackgroundColor = .barFill
        configuration.baseForegroundColor = .label
        let control = UIPasteControl(configuration: configuration)
        control.target = context.coordinator
        return control
    }

    func updateUIView(_ control: UIPasteControl, context: Context) {
        context.coordinator.onPaste = onPaste
    }

    final class Coordinator: NSObject, UIPasteConfigurationSupporting {
        var onPaste: ([NSItemProvider]) -> Void
        var pasteConfiguration: UIPasteConfiguration? = UIPasteConfiguration(
            acceptableTypeIdentifiers: [UTType.image.identifier])

        init(onPaste: @escaping ([NSItemProvider]) -> Void) {
            self.onPaste = onPaste
        }

        func canPaste(_ itemProviders: [NSItemProvider]) -> Bool {
            itemProviders.contains { $0.hasItemConformingToTypeIdentifier(UTType.image.identifier) }
        }

        func paste(itemProviders: [NSItemProvider]) {
            onPaste(itemProviders)
        }
    }
}

// MARK: - Styling

extension Color {
    static let editorBackground = Color(uiColor: .editorBackground)
}

extension UIColor {
    /// What Photos shows around an extension: plain white, or black in dark
    /// mode. Matching it keeps the edges seamless where Photos insets the
    /// extension, as it does on an iPhone held sideways.
    static let editorBackground = UIColor.systemBackground

    /// The settled colour of the glass bar over that backdrop.
    static let barFill = UIColor { traits in
        UIColor(white: traits.userInterfaceStyle == .dark ? 0.125 : 0.985, alpha: 1)
    }
}

extension View {
    /// The floating glass of the system's own bars and buttons.
    func floatingGlass(in shape: some Shape, tint: Color? = nil) -> some View {
        glassEffect(.regular.tint(tint).interactive(), in: shape)
    }
}
