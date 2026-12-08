import SwiftUI
import UIKit

/// Covers the entire window, including presented sheets, before app-switcher snapshots.
struct PrivacyShield: UIViewRepresentable {
    func makeUIView(context: Context) -> PrivacyShieldView { PrivacyShieldView() }
    func updateUIView(_ uiView: PrivacyShieldView, context: Context) {}
}

final class PrivacyShieldView: UIView {
    private var cover: UIView?
    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        NotificationCenter.default.addObserver(self, selector: #selector(hideContent), name: UIApplication.willResignActiveNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(showContent), name: UIApplication.didBecomeActiveNotification, object: nil)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }
    @objc private func hideContent() {
        guard cover == nil, let window else { return }
        let view = UIView(frame: window.bounds)
        view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.backgroundColor = .systemGroupedBackground
        let icon = UIImageView(image: UIImage(systemName: "lock.shield.fill"))
        icon.tintColor = UIColor(Color.alphaTeal); icon.contentMode = .scaleAspectFit
        icon.frame = CGRect(x: (view.bounds.width - 70) / 2, y: (view.bounds.height - 70) / 2, width: 70, height: 70)
        icon.autoresizingMask = [.flexibleLeftMargin, .flexibleRightMargin, .flexibleTopMargin, .flexibleBottomMargin]
        view.addSubview(icon); window.addSubview(view); cover = view
    }
    @objc private func showContent() { cover?.removeFromSuperview(); cover = nil }
    deinit { NotificationCenter.default.removeObserver(self) }
}
