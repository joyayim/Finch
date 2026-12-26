import AppKit
import SwiftUI

public final class ClippedVisualEffectView: NSVisualEffectView {
    public var maskCornerRadius: CGFloat = 18 {
        didSet {
            if abs(oldValue - maskCornerRadius) > 0.25 {
                updateCornerMask()
            }
        }
    }

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        configure()
    }

    public required init?(coder: NSCoder) {
        super.init(coder: coder)
        configure()
    }

    private func configure() {
        blendingMode = .behindWindow
        material = .hudWindow
        state = .active
        appearance = NSAppearance(named: .vibrantDark)
        wantsLayer = true
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        updateCornerMask()
    }

    public override func layout() {
        super.layout()
        layer?.cornerRadius = maskCornerRadius
        layer?.cornerCurve = .continuous
        layer?.masksToBounds = true
        updateCornerMask()
    }

    private func updateCornerMask() {
        let r = max(2.0, min(maskCornerRadius, 60.0))
        let side = r * 2.0 + 6.0
        let size = NSSize(width: side, height: side)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: r, left: r, bottom: r, right: r)
        image.resizingMode = .stretch
        self.maskImage = image
        self.layer?.cornerRadius = r
    }
}

public struct BehindWindowBlurView: NSViewRepresentable {
    public let cornerRadius: CGFloat

    public init(cornerRadius: CGFloat) {
        self.cornerRadius = cornerRadius
    }

    public func makeNSView(context: Context) -> ClippedVisualEffectView {
        let view = ClippedVisualEffectView(frame: .zero)
        view.maskCornerRadius = cornerRadius
        return view
    }

    public func updateNSView(_ nsView: ClippedVisualEffectView, context: Context) {
        nsView.blendingMode = .behindWindow
        nsView.material = .hudWindow
        nsView.state = .active
        nsView.appearance = NSAppearance(named: .vibrantDark)
        nsView.maskCornerRadius = cornerRadius
    }
}

public struct IslandMaterialBackground: View {
    public let theme: MaterialTheme
    public let cornerRadius: CGFloat
    public var centerCutoutGapWidth: CGFloat
    public var interactive: Bool

    public init(
        theme: MaterialTheme,
        cornerRadius: CGFloat,
        centerCutoutGapWidth: CGFloat = 0,
        interactive: Bool = true
    ) {
        self.theme = theme
        self.cornerRadius = cornerRadius
        self.centerCutoutGapWidth = centerCutoutGapWidth
        self.interactive = interactive
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        switch theme {
        case .liquidGlass:
            ZStack {
                BehindWindowBlurView(cornerRadius: cornerRadius)
                    .clipShape(shape)

                // NotchNook Pro 2.0 Liquid Glass: deep #040406 upper band melting into
                // genuinely translucent glass lens refraction along the bottom 38%
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color(red: 0.015, green: 0.015, blue: 0.025).opacity(0.95), location: 0.00),
                            .init(color: Color(red: 0.03, green: 0.035, blue: 0.05).opacity(0.84), location: 0.54),
                            .init(color: Color(red: 0.06, green: 0.07, blue: 0.10).opacity(0.52), location: 0.82),
                            .init(color: Color(red: 0.08, green: 0.09, blue: 0.13).opacity(0.34), location: 1.00)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                // Subtle bottom glass lens specular sheen
                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.clear, location: 0.84),
                            .init(color: Color.white.opacity(0.14), location: 1.00)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                rimStroke(shape: shape, topOpacity: 0.18, bottomOpacity: 0.22, lineWidth: 0.85)
            }
            .shadow(color: .black.opacity(0.46), radius: 22, x: 0, y: 12)
            .allowsHitTesting(false)

        case .clearGlass:
            ZStack {
                BehindWindowBlurView(cornerRadius: cornerRadius)
                    .clipShape(shape)

                shape.fill(
                    LinearGradient(
                        stops: [
                            .init(color: Color.black.opacity(0.96), location: 0.00),
                            .init(color: Color.black.opacity(0.92), location: 0.14),
                            .init(color: Color(red: 0.04, green: 0.05, blue: 0.08).opacity(0.64), location: 0.32),
                            .init(color: Color(red: 0.04, green: 0.05, blue: 0.08).opacity(0.58), location: 1.00)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                rimStroke(shape: shape, topOpacity: 0.22, bottomOpacity: 0.12, lineWidth: 0.85)
            }
            .shadow(color: .black.opacity(0.36), radius: 18, x: 0, y: 8)
            .allowsHitTesting(false)

        case .proledBlack:
            shape
                .fill(Color.black)
                .overlay {
                    rimStroke(shape: shape, topOpacity: 0.14, bottomOpacity: 0.14, lineWidth: 0.75)
                }
                .shadow(color: .black.opacity(0.58), radius: 20, x: 0, y: 9)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private func rimStroke(
        shape: RoundedRectangle,
        topOpacity: Double,
        bottomOpacity: Double,
        lineWidth: CGFloat
    ) -> some View {
        let baseStroke = shape.strokeBorder(
            LinearGradient(
                colors: [
                    Color.white.opacity(topOpacity),
                    Color.white.opacity((topOpacity + bottomOpacity) * 0.5),
                    Color.white.opacity(bottomOpacity)
                ],
                startPoint: .top,
                endPoint: .bottom
            ),
            lineWidth: lineWidth
        )

        if centerCutoutGapWidth > 0 {
            baseStroke.mask {
                ZStack(alignment: .top) {
                    Rectangle().fill(Color.white)
                    Rectangle()
                        .fill(Color.black)
                        .frame(width: centerCutoutGapWidth, height: 10)
                }
                .compositingGroup()
                .luminanceToAlpha()
            }
        } else {
            baseStroke
        }
    }
}

/// Pure transparent spacer reserving room for MacBook's native Dynamic Island.
/// Never draws a competing capsule, border, or active dot over the native island.
public struct CameraCutoutMask: View {
    public let size: CGSize
    public var showActiveDot: Bool
    public var dotColor: Color

    public init(size: CGSize, showActiveDot: Bool = false, dotColor: Color = .green) {
        self.size = size
        self.showActiveDot = showActiveDot
        self.dotColor = dotColor
    }

    public var body: some View {
        Color.clear
            .frame(width: size.width, height: size.height)
            .allowsHitTesting(false)
    }
}

public struct AudioSpectrumView: View {
    public let bins: [CGFloat]
    public let barCount: Int
    public let tintStart: Color
    public let tintEnd: Color
    public let maxHeight: CGFloat

    public init(
        bins: [CGFloat],
        barCount: Int = 5,
        tintStart: Color = Color(hex: "#A855F7"),
        tintEnd: Color = Color(hex: "#EC4899"),
        maxHeight: CGFloat = 14
    ) {
        self.bins = bins
        self.barCount = barCount
        self.tintStart = tintStart
        self.tintEnd = tintEnd
        self.maxHeight = maxHeight
    }

    public var body: some View {
        HStack(spacing: 2.2) {
            ForEach(0..<barCount, id: \.self) { idx in
                let value = bins.isEmpty ? 0.25 : bins[idx % bins.count]
                Capsule(style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [tintStart, tintEnd],
                            startPoint: .bottom,
                            endPoint: .top
                        )
                    )
                    .frame(width: 2.4, height: max(3.0, value * maxHeight))
                    .animation(.easeOut(duration: 0.12), value: value)
            }
        }
        .frame(height: maxHeight)
    }
}

public struct IslandCardSurface: ViewModifier {
    public var cornerRadius: CGFloat
    public var tintOpacity: Double

    public func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.black.opacity(0.28))
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(Color.white.opacity(tintOpacity))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.09), lineWidth: 0.75)
                )
            )
    }
}

public struct FloatingDockBackground: View {
    public init() {}

    public var body: some View {
        let capsule = Capsule(style: .continuous)
        ZStack {
            BehindWindowBlurView(cornerRadius: 21)
                .clipShape(capsule)
            capsule.fill(Color.black.opacity(0.72))
            capsule.strokeBorder(
                LinearGradient(
                    colors: [Color.white.opacity(0.24), Color.white.opacity(0.12)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 0.85
            )
        }
        .shadow(color: .black.opacity(0.45), radius: 16, x: 0, y: 8)
        .allowsHitTesting(false)
    }
}

public extension View {
    func islandCard(cornerRadius: CGFloat = 18, tintOpacity: Double = 0.055) -> some View {
        modifier(IslandCardSurface(cornerRadius: cornerRadius, tintOpacity: tintOpacity))
    }
}
