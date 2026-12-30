import SwiftUI
import UIKit
import XCTest

/// Lays the extension's screen out for real. A layout that never settles
/// (which freezes the extension) shows up here as a test that never returns.
@MainActor
final class OverwriteViewTests: XCTestCase {
    // Marked deprecated only to quiet the warning for the scene-less window
    // below: a unit test has no window scene to attach one to.
    @available(iOS, deprecated: 26.0)
    func testLayoutSettlesInEveryState() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("view-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        let current = solidImage(.systemTeal, size: CGSize(width: 200, height: 300))
        let replacementURL = directory.appendingPathComponent("new.jpg")
        try XCTUnwrap(solidImage(.systemRed, size: CGSize(width: 300, height: 200)).jpegData(compressionQuality: 0.9))
            .write(to: replacementURL)
        let replacement = try ReplacementImage(fileURL: replacementURL)

        // iPhone portrait and landscape, a narrow Slide Over column, an iPad.
        let sizes = [CGSize(width: 402, height: 874), CGSize(width: 874, height: 402),
                     CGSize(width: 320, height: 568), CGSize(width: 834, height: 1210)]
        for size in sizes {
            for (comparing, peeking) in [(false, false), (false, true), (true, false)] {
                let model = OverwriteModel()
                model.currentImage = current
                let window = UIWindow()
                window.frame = CGRect(origin: .zero, size: size)
                let host = UIHostingController(
                    rootView: OverwriteView(model: model, isComparing: comparing, isPeeking: peeking))
                window.rootViewController = host
                window.isHidden = false
                settle(host)   // nothing chosen yet
                model.setReplacement(replacement, source: "test")
                settle(host)   // replacement chosen
                window.isHidden = true
            }
        }
    }

    private func settle(_ host: UIViewController) {
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    }

    private func solidImage(_ color: UIColor, size: CGSize) -> UIImage {
        UIGraphicsImageRenderer(size: size).image { context in
            color.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }
}

@MainActor
final class CompareViewTests: XCTestCase {
    /// A drag must cost only frame changes: measure 600 line moves.
    func testDragIsCheap() {
        let size = CGSize(width: 402, height: 600)
        let before = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 1800)).image { context in
            UIColor.systemTeal.setFill(); context.fill(CGRect(x: 0, y: 0, width: 1200, height: 1800))
        }
        let view = CompareView(before: before, after: before)
        view.frame = CGRect(origin: .zero, size: size)
        view.layoutIfNeeded()
        measure {
            for step in 0..<600 {
                view.accessibilityIncrement()
                if step % 10 == 0 { view.accessibilityDecrement() }
                view.layoutIfNeeded()
            }
        }
        XCTAssertEqual(view.split, 1, accuracy: 0.001)
    }

    func testNudgingClampsAndReports() {
        let image = UIGraphicsImageRenderer(size: CGSize(width: 10, height: 10)).image { _ in }
        let view = CompareView(before: image, after: image)
        view.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        view.layoutIfNeeded()
        XCTAssertEqual(view.accessibilityValue, "50 percent original")
        for _ in 0..<8 { view.accessibilityIncrement() }
        XCTAssertEqual(view.split, 1, accuracy: 0.001)
        XCTAssertEqual(view.accessibilityValue, "100 percent original")
        for _ in 0..<15 { view.accessibilityDecrement() }
        XCTAssertEqual(view.split, 0, accuracy: 0.001)
    }
}
