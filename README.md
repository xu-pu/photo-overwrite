# Photo Overwrite

A Photos editing extension for iPhone and iPad that replaces a photo with any
other image. The swap is saved as an ordinary Photos edit, so the original is
kept and **Edit → Revert** brings it back.

## Using it

1. In Photos, open a photo and tap **Edit**.
2. Tap **•••**, then **Extensions**, then **Photo Overwrite**.
3. Pick the new image from your **Library**, from **Files**, or **Paste** it.
4. Check it:
   - touch and hold the preview to see the original;
   - or tap the compare button (next to Done) and drag the line across.
     The slider is a small UIKit view (`Extension/CompareView.swift`) that only
     moves frames while dragging, so it stays smooth on large photos.
   The original is stretched to the new image's shape so the two line up.
5. Tap **Done**. To undo later: open the photo, **Edit**, **Revert**.

The app itself only shows these instructions. It asks for no permissions: it
sees the photo being edited and the image you pick, nothing else.

## Building

Requires Xcode 27 and [XcodeGen](https://github.com/yonaskolb/XcodeGen)
(`brew install xcodegen`). The Xcode project is generated, not checked in by
hand, so regenerate it after changing `project.yml` or adding files:

```bash
xcodegen generate
```

```bash
xcodebuild test -project PhotoOverwrite.xcodeproj -scheme PhotoOverwrite -destination 'platform=iOS Simulator,name=iPhone 17'
```

Minimum system: iOS / iPadOS 27.

### On your own iPhone or iPad (free Apple account)

1. Plug the device in (or pair it over Wi-Fi), unlock it and tap **Trust**.
2. On the device: **Settings → Privacy & Security → Developer Mode** on, then
   restart and confirm. (The switch only appears once the device has been
   connected to Xcode.)
3. In Xcode, open `PhotoOverwrite.xcodeproj`, pick the **PhotoOverwrite**
   scheme and your device at the top, and press **Run** (⌘R).
4. The first launch is refused as an untrusted developer. On the device:
   **Settings → General → VPN & Device Management**, tap your Apple ID, then
   **Trust**. Run again.
5. Use it from Photos as described above. The app only shows instructions.

With a free account the install expires after 7 days; press Run again to
renew it.

## Layout

| Path | What it holds |
| --- | --- |
| `App/` | The instructions-only host app and the app icon |
| `Extension/` | The Photos editing extension: controller, state, and the one screen |
| `Shared/ReplacementImage.swift` | Reading the chosen image and writing it out for Photos |
| `Resources/` | Translations (English, German, Simplified Chinese) and the privacy manifest |
| `Tests/` | Unit tests for the image handling, and a layout test for the screen |
| `Tools/make-icon.swift` | Draws the app icon (light, dark, tinted) |
| `Tools/make-screenshots.swift` | Composes the App Store screenshots from simulator captures |
| `AppStore/` | Listing text, privacy policy, screenshots |

## How the overwrite works

Photos hands the extension the photo being edited and asks for a rendered
result plus some "adjustment data". The extension returns the chosen image as
that result. Photos stores it beside the untouched original, which is what
makes Revert possible.

Two details in `ReplacementImage`:

- **Upright, supported files are copied byte for byte**, so quality, metadata
  and HDR are preserved exactly.
- **Files that rely on a rotation tag are re-rendered upright.** Photos
  rejects them otherwise ("Unable to Save Changes"). This covers most portrait
  photos straight from a camera. The re-render is high quality (0.95) and
  carries the HDR gain map across. Formats Photos won't take as an edit, such
  as PNG or TIFF, are converted to HEIC the same way.

## Releasing

See [RELEASE.md](RELEASE.md). Store text, screenshots and the privacy policy
are in `AppStore/`.

## Things worth knowing

- **Done with nothing chosen** shows Photos' own "Unable to Save Changes"
  alert and returns to the editor with the photo untouched. Photos gives an
  extension no way to disable Done or to leave quietly; the alternatives
  (waiting, or cancelling the request) lock or blank the screen.
- **The original is covered, not removed.** Anyone who can open the photo can
  revert it, on this device or any device synced through iCloud Photos.
- **Live Photos and videos:** only still images are offered to the extension.
- **HDR on re-rendered photos** is verified on macOS with the same code, but
  the iOS simulator cannot read gain-map data, so the test for it only runs
  for real on a device.
- **Paste during development:** after reinstalling the app, an image copied
  before the reinstall is refused by iOS. Copy it again.
