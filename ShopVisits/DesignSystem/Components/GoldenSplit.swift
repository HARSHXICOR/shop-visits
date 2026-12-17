import SwiftUI

/// Places two views side by side, 61.8% and 38.2% of the width.
struct GoldenSplit: Layout {
    var spacing = Spacing.m

    private func widths(in total: CGFloat) -> [CGFloat] {
        let available = max(total - spacing, 0)
        return [available * Golden.major, available * Golden.minor]
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        let heights = zip(subviews, widths(in: width)).map { view, width in
            view.sizeThatFits(.init(width: width, height: nil)).height
        }
        return CGSize(width: width, height: heights.max() ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        for (view, width) in zip(subviews, widths(in: bounds.width)) {
            view.place(at: CGPoint(x: x + width / 2, y: bounds.midY), anchor: .center,
                       proposal: .init(width: width, height: nil))
            x += width + spacing
        }
    }
}
