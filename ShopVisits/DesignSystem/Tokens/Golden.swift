import CoreGraphics

/// The golden ratio, used for spacing and proportions. Text sizes and tap
/// targets follow Apple's guidelines instead. See docs/DESIGN_SYSTEM.md.
enum Golden {
    static let ratio: CGFloat = 1.618
    /// 61.8%: the larger share of a golden split.
    static let major: CGFloat = 1 / ratio
    /// 38.2%: the smaller share.
    static let minor: CGFloat = 1 - major
}

/// Fibonacci steps: each is about 1.618 times the one before.
enum Spacing {
    static let xs: CGFloat = 5
    static let s: CGFloat = 8
    static let m: CGFloat = 13
    static let l: CGFloat = 21
    static let xl: CGFloat = 34
    static let xxl: CGFloat = 55
}

enum Radius {
    static let control: CGFloat = 13
    static let card: CGFloat = 21
}

enum Size {
    /// Apple's smallest comfortable tap target. Never go below this.
    static let minimumTarget: CGFloat = 44
    static let button: CGFloat = 55
}
