import SwiftUI

/// The whole app: Photo Overwrite does its work inside Photos, so opening the
/// app only explains how to get there.
struct InstructionsView: View {
    @Environment(\.openURL) private var openURL

    private let steps: [(symbol: String, text: String)] = [
        ("photo", "Open a photo in Photos and tap Edit."),
        ("ellipsis.circle", "Tap the ••• button, then choose Overwrite. The first time, tap More and turn Overwrite on."),
        ("square.and.arrow.down.on.square", "Pick the image to put in its place: from your library, from Files, or pasted from the clipboard."),
        ("checkmark.circle", "Tap Done. The photo now shows the new image."),
        ("arrow.uturn.backward.circle", "To undo, open the photo, tap Edit, then Revert. Photos always keeps the original."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Photo Overwrite")
                        .font(.largeTitle.bold())
                    Text("Replace any photo with another image, right inside Photos. The swap is saved as an edit, so you can always revert it.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                VStack(alignment: .leading, spacing: 20) {
                    ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Image(systemName: step.symbol)
                                .font(.title3)
                                .foregroundStyle(.tint)
                                .frame(width: 30)
                                .accessibilityHidden(true)
                            Text(step.text)
                                .accessibilityLabel("Step \(index + 1). \(step.text)")
                        }
                    }
                }

                Button {
                    if let url = URL(string: "photos-redirect://") { openURL(url) }
                } label: {
                    Text("Open Photos")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                Text("Photo Overwrite needs no permissions. It only sees the photo you're editing and the image you pick.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .frame(maxWidth: 560, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }
}
