import SwiftUI
import UIKit

/// The before/after slider. Built in UIKit so a drag only moves two plain
/// frames per touch: no SwiftUI update, no mask, no off-screen rendering.
struct CompareCanvas: UIViewRepresentable {
    let before: UIImage
    let after: UIImage

    func makeUIView(context: Context) -> CompareView {
        CompareView(before: before, after: after)
    }

    func updateUIView(_ view: CompareView, context: Context) {
        view.setImages(before: before, after: after)
    }
}

final class CompareView: UIView {
    /// Fraction of the width showing the original, from the leading edge.
    private(set) var split: CGFloat = 0.5

    private let afterView = UIImageView()
    private let beforeClip = UIView()
    private let beforeView = UIImageView()
    private let line = UIView()
    private let knob = UIView()

    init(before: UIImage, after: UIImage) {
        super.init(frame: .zero)
        // Both images fill the same frame, so a slightly differently shaped
        // original is stretched to line up with the replacement.
        for imageView in [afterView, beforeView] {
            imageView.contentMode = .scaleToFill
            imageView.isUserInteractionEnabled = false
        }
        beforeClip.clipsToBounds = true
        beforeClip.isUserInteractionEnabled = false
        addSubview(afterView)
        addSubview(beforeClip)
        beforeClip.addSubview(beforeView)

        line.backgroundColor = .white
        line.layer.shadowColor = UIColor.black.cgColor
        line.layer.shadowOpacity = 0.35
        line.layer.shadowRadius = 2
        line.layer.shadowOffset = .zero
        addSubview(line)

        knob.backgroundColor = .white
        knob.layer.shadowColor = UIColor.black.cgColor
        knob.layer.shadowOpacity = 0.3
        knob.layer.shadowRadius = 3
        knob.layer.shadowOffset = CGSize(width: 0, height: 1)
        let chevrons = UIImageView(image: UIImage(
            systemName: "chevron.left.chevron.right",
            withConfiguration: UIImage.SymbolConfiguration(pointSize: 12, weight: .bold)))
        chevrons.tintColor = .black
        chevrons.translatesAutoresizingMaskIntoConstraints = false
        knob.addSubview(chevrons)
        NSLayoutConstraint.activate([
            chevrons.centerXAnchor.constraint(equalTo: knob.centerXAnchor),
            chevrons.centerYAnchor.constraint(equalTo: knob.centerYAnchor),
        ])
        addSubview(knob)

        // A press with no minimum duration acts on touch-down, so the line
        // jumps to the finger at once and then follows it.
        let press = UILongPressGestureRecognizer(target: self, action: #selector(track(_:)))
        press.minimumPressDuration = 0
        press.allowableMovement = .greatestFiniteMagnitude
        addGestureRecognizer(press)

        isAccessibilityElement = true
        accessibilityTraits = .adjustable
        accessibilityLabel = String(localized: "Comparison with the original")
        updateAccessibilityValue()

        setImages(before: before, after: after)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func setImages(before: UIImage, after: UIImage) {
        if beforeView.image !== before { beforeView.image = before }
        if afterView.image !== after { afterView.image = after }
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        afterView.frame = bounds
        beforeView.frame = bounds
        placeLine()
    }

    /// The only work done per touch: three frame changes, no animation.
    private func placeLine() {
        let x = (bounds.width * split).rounded()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        beforeClip.frame = CGRect(x: 0, y: 0, width: x, height: bounds.height)
        line.frame = CGRect(x: x - 1, y: 0, width: 2, height: bounds.height)
        line.layer.shadowPath = UIBezierPath(rect: line.bounds).cgPath
        knob.frame = CGRect(x: x - 16, y: bounds.midY - 16, width: 32, height: 32)
        knob.layer.cornerRadius = 16
        knob.layer.shadowPath = UIBezierPath(ovalIn: knob.bounds).cgPath
        CATransaction.commit()
    }

    @objc private func track(_ press: UILongPressGestureRecognizer) {
        guard bounds.width > 0 else { return }
        switch press.state {
        case .began, .changed:
            split = min(max(press.location(in: self).x / bounds.width, 0), 1)
            placeLine()
        case .ended, .cancelled, .failed:
            updateAccessibilityValue()
        default:
            break
        }
    }

    private func updateAccessibilityValue() {
        accessibilityValue = String(localized: "\(Int((split * 100).rounded())) percent original")
    }

    override func accessibilityIncrement() { nudge(by: 0.1) }
    override func accessibilityDecrement() { nudge(by: -0.1) }

    private func nudge(by step: CGFloat) {
        split = min(max(split + step, 0), 1)
        placeLine()
        updateAccessibilityValue()
    }
}
