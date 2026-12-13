import UIKit

/// The hint is decorative, never a second AX element or touch target.
final class WMHintKeyButton: UIButton {
    private var hintLabel: UILabel?
    private var hintStyle = WMKeyHintStyle()

    func configureHint(_ glyph: String, style: WMKeyHintStyle, ink: UIColor?) {
        let label = UILabel()
        label.text = glyph
        label.font = .systemFont(ofSize: style.size.points)
        label.textColor = ink
        label.textAlignment = .center
        label.isAccessibilityElement = false
        label.isUserInteractionEnabled = false
        label.isHidden = true
        hintStyle = style
        hintLabel?.removeFromSuperview()
        hintLabel = label
        addSubview(label)
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard let label = hintLabel else { return }
        let primary = imageView.flatMap { $0.image == nil ? nil : $0.frame }
            ?? titleLabel?.frame ?? .zero
        if let frame = hintStyle.frame(keySize: bounds.size, hintSize: label.intrinsicContentSize, primary: primary) {
            label.frame = frame
            label.isHidden = false
        } else {
            label.isHidden = true
        }
    }
}
