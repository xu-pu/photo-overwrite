import SwiftUI

/// The whole app: Photo Overwrite does its work inside Photos, so opening the
/// app only explains how to get there. Laid out like a system welcome screen.
struct InstructionsView: View {
    @Environment(\.openURL) private var openURL

    private struct Step: Identifiable {
        let id: Int
        let symbol: String
        let title: LocalizedStringKey
        let detail: LocalizedStringKey
    }

    private var steps: [Step] {
        [
            Step(id: 1, symbol: "slider.horizontal.3",
                 title: "Edit a photo",
                 detail: "In Photos, open the photo you want to replace and tap Edit."),
            Step(id: 2, symbol: "ellipsis.circle",
                 title: "Choose Photo Overwrite",
                 detail: "Tap the ••• button, then Extensions, then Photo Overwrite."),
            Step(id: 3, symbol: "photo.badge.plus",
                 title: "Pick the new image",
                 detail: "Take it from your library, from Files or from the clipboard, then tap Done."),
            Step(id: 4, symbol: "arrow.uturn.backward.circle",
                 title: "Revert anytime",
                 detail: "Photos keeps the original. To get it back, open the photo, tap Edit, then Revert."),
        ]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 36) {
                VStack(spacing: 10) {
                    Text("Photo Overwrite")
                        .font(.largeTitle.bold())
                        .multilineTextAlignment(.center)
                    Text("Replace any photo with another image, right inside Photos.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 44)

                VStack(alignment: .leading, spacing: 26) {
                    ForEach(steps) { step in
                        HStack(alignment: .top, spacing: 16) {
                            Image(systemName: step.symbol)
                                .font(.system(size: 30, weight: .regular))
                                .foregroundStyle(.tint)
                                .frame(width: 44)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(step.title)
                                    .font(.headline)
                                Text(step.detail)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }

                Text("Photo Overwrite needs no permissions. It only sees the photo you're editing and the image you choose.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom) {
            openPhotosButton
                .padding(.horizontal, 32)
                .padding(.top, 28)
                .padding(.bottom, 12)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
                // Fades out whatever scrolls underneath, which only happens
                // at large text sizes or on small screens.
                .background {
                    LinearGradient(
                        colors: [Color(.systemBackground).opacity(0), Color(.systemBackground)],
                        startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45))
                        .ignoresSafeArea(edges: .bottom)
                }
        }
    }

    private var openPhotosButton: some View {
        Button {
            if let url = URL(string: "photos-redirect://") { openURL(url) }
        } label: {
            Text("Open Photos")
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
        }
        .buttonStyle(.glassProminent)
        .controlSize(.large)
    }
}
