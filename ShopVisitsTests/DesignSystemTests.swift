import SwiftUI
import Testing
import UIKit
@testable import ShopVisits

/// Text must reach 4.5:1 contrast in light, dark and increased contrast.
@MainActor
struct DesignSystemTests {
    @Test(arguments: [UIUserInterfaceStyle.light, .dark], [UIAccessibilityContrast.normal, .high])
    func textIsReadable(style: UIUserInterfaceStyle, contrast: UIAccessibilityContrast) {
        let traits = UITraitCollection {
            $0.userInterfaceStyle = style
            $0.accessibilityContrast = contrast
        }
        let card = rgb(.secondarySystemGroupedBackground, traits)
        #expect(ratio(rgb(UIColor(resource: .onBrand), traits), rgb(UIColor(resource: .brand), traits)) >= 4.5)
        for resource in [ColorResource.brand, .success, .warning] {
            let text = rgb(UIColor(resource: resource), traits)
            let opacity = CGFloat(StatusBadge.backgroundOpacity)
            let badge: [CGFloat] = zip(text, card).map { $0 * opacity + $1 * (1 - opacity) }
            #expect(ratio(text, badge) >= 4.5)
        }
    }

    private func rgb(_ color: UIColor, _ traits: UITraitCollection) -> [CGFloat] {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0
        color.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: nil)
        return [r, g, b]
    }

    private func ratio(_ a: [CGFloat], _ b: [CGFloat]) -> CGFloat {
        func luminance(_ c: [CGFloat]) -> CGFloat {
            let l = c.map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
            return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2]
        }
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}
