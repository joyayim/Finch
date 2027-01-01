import AppKit
import CoreGraphics
import Foundation

public struct ScreenIslandMetrics: Equatable, Sendable {
    public let screenFrame: CGRect
    public let menuBarHeight: CGFloat
    public let cutoutRectInScreen: CGRect
    public let isDynamicIslandCutout: Bool
    public let supportsDirectTouch: Bool
    public let recommendedTopMargin: CGFloat
    public let cameraMaskSize: CGSize
    public let systemIslandSafeSize: CGSize
    public let displayName: String

    public init(
        screenFrame: CGRect,
        menuBarHeight: CGFloat,
        cutoutRectInScreen: CGRect,
        isDynamicIslandCutout: Bool,
        supportsDirectTouch: Bool,
        recommendedTopMargin: CGFloat,
        cameraMaskSize: CGSize,
        systemIslandSafeSize: CGSize = CGSize(width: 144.0, height: 36.0),
        displayName: String = "Built-in XDR Display"
    ) {
        self.screenFrame = screenFrame
        self.menuBarHeight = menuBarHeight
        self.cutoutRectInScreen = cutoutRectInScreen
        self.isDynamicIslandCutout = isDynamicIslandCutout
        self.supportsDirectTouch = supportsDirectTouch
        self.recommendedTopMargin = recommendedTopMargin
        self.cameraMaskSize = cameraMaskSize
        self.systemIslandSafeSize = systemIslandSafeSize
        self.displayName = displayName
    }

    public static let fallbackM5Pro14 = ScreenIslandMetrics.resolve(
        screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 993),
        safeAreaTop: 40,
        leftAux: CGRect(x: 0, y: 953, width: 726.5, height: 40),
        rightAux: CGRect(x: 785.5, y: 953, width: 726.5, height: 40),
        hasDirectTouch: true,
        displayName: "Built-in Retina Display"
    )

    public static func resolve(
        screenFrame: CGRect,
        safeAreaTop: CGFloat,
        leftAux: CGRect?,
        rightAux: CGRect?,
        hasDirectTouch: Bool,
        displayName: String = "Built-in XDR Display"
    ) -> ScreenIslandMetrics {
        let menuBarHeight = max(safeAreaTop, 32.0)
        let compactPillHeight: CGFloat = 36.0
        let recommendedTopMargin: CGFloat = menuBarHeight >= 38.0
            ? 5.0
            : max(3.0, (menuBarHeight - compactPillHeight) / 2.0)

        let cutoutRect: CGRect
        let isDynamicIslandCutout: Bool

        if let left = leftAux,
           let right = rightAux,
           !left.isEmpty,
           !right.isEmpty,
           right.minX > left.maxX {
            let width = right.minX - left.maxX
            let centerX = (left.maxX + right.minX) / 2.0
            let height = compactPillHeight
            let originY = screenFrame.maxY - recommendedTopMargin - height
            cutoutRect = CGRect(
                x: centerX - width / 2.0,
                y: originY,
                width: width,
                height: height
            )
            isDynamicIslandCutout = width > 0 && width <= 120.0
        } else {
            let virtualWidth: CGFloat = 59.0
            let originY = screenFrame.maxY - recommendedTopMargin - compactPillHeight
            cutoutRect = CGRect(
                x: screenFrame.midX - virtualWidth / 2.0,
                y: originY,
                width: virtualWidth,
                height: compactPillHeight
            )
            isDynamicIslandCutout = false
        }

        let maskWidth = max(cutoutRect.width + 4.0, 63.0)
        let cameraMaskSize = CGSize(width: maskWidth, height: compactPillHeight)
        let systemIslandSafeSize = CGSize(width: 144.0, height: compactPillHeight)

        return ScreenIslandMetrics(
            screenFrame: screenFrame,
            menuBarHeight: menuBarHeight,
            cutoutRectInScreen: cutoutRect,
            isDynamicIslandCutout: isDynamicIslandCutout,
            supportsDirectTouch: hasDirectTouch,
            recommendedTopMargin: recommendedTopMargin,
            cameraMaskSize: cameraMaskSize,
            systemIslandSafeSize: systemIslandSafeSize,
            displayName: displayName
        )
    }

    @MainActor
    public static func resolve(for screen: NSScreen) -> ScreenIslandMetrics {
        let leftRect = screen.auxiliaryTopLeftArea
        let rightRect = screen.auxiliaryTopRightArea
        let hasTouch = supportsDirectTouch(screen)
        return resolve(
            screenFrame: screen.frame,
            safeAreaTop: screen.safeAreaInsets.top,
            leftAux: leftRect,
            rightAux: rightRect,
            hasDirectTouch: hasTouch,
            displayName: screen.localizedName
        )
    }

    @MainActor
    private static func supportsDirectTouch(_ screen: NSScreen) -> Bool {
        if #available(macOS 27.0, *) {
            return screen.touchCapabilities.contains(.multiTouch)
        }
        return false
    }

    @MainActor
    public static func resolvePreferredScreen() -> (NSScreen?, ScreenIslandMetrics) {
        let screens = NSScreen.screens
        if let touchScreen = screens.first(where: { supportsDirectTouch($0) }) {
            return (touchScreen, resolve(for: touchScreen))
        }
        if let main = NSScreen.main ?? screens.first {
            return (main, resolve(for: main))
        }
        return (nil, .fallbackM5Pro14)
    }
}
