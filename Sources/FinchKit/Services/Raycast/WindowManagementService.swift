import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

public enum WindowManagementAction: String, CaseIterable, Identifiable, Hashable, Sendable {
    case leftHalf
    case rightHalf
    case topHalf
    case bottomHalf
    case maximize
    case center
    case nextDisplay

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .leftHalf: "rectangle.lefthalf.inset.filled"
        case .rightHalf: "rectangle.righthalf.inset.filled"
        case .topHalf: "rectangle.tophalf.inset.filled"
        case .bottomHalf: "rectangle.bottomhalf.inset.filled"
        case .maximize: "arrow.up.left.and.arrow.down.right"
        case .center: "rectangle.center.inset.filled"
        case .nextDisplay: "display.2"
        }
    }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        let text = switch self {
        case .leftHalf: LocalizedText("左半屏", "左半螢幕", "Left Half", "左半分")
        case .rightHalf: LocalizedText("右半屏", "右半螢幕", "Right Half", "右半分")
        case .topHalf: LocalizedText("上半屏", "上半螢幕", "Top Half", "上半分")
        case .bottomHalf: LocalizedText("下半屏", "下半螢幕", "Bottom Half", "下半分")
        case .maximize: LocalizedText("最大化窗口", "最大化視窗", "Maximize", "最大化")
        case .center: LocalizedText("居中窗口 (70%)", "置中視窗 (70%)", "Center (70% Screen)", "中央配置 (70%)")
        case .nextDisplay: LocalizedText("移至下一显示器", "移至下一個顯示器", "Next Display", "次のディスプレイへ")
        }
        return resolveNookText(text, in: lang)
    }

    public func localizedSubtitle(in lang: ResolvedLanguage) -> String {
        resolveNookText(
            LocalizedText("窗口管理", "視窗管理", "Window Management", "ウィンドウ管理"),
            in: lang
        )
    }

    public var searchKeywords: [String] {
        switch self {
        case .leftHalf:
            ["window", "left half", "left", "snap left", "tile left", "half left", "窗口", "左半屏", "分屏"]
        case .rightHalf:
            ["window", "right half", "right", "snap right", "tile right", "half right", "窗口", "右半屏", "分屏"]
        case .topHalf:
            ["window", "top half", "top", "upper", "snap top", "tile top", "窗口", "上半屏", "分屏"]
        case .bottomHalf:
            ["window", "bottom half", "bottom", "lower", "snap bottom", "tile bottom", "窗口", "下半屏", "分屏"]
        case .maximize:
            ["window", "maximize", "full", "fill", "zoom", "expand", "窗口", "最大化", "全屏"]
        case .center:
            ["window", "center", "centre", "middle", "70%", "窗口", "居中"]
        case .nextDisplay:
            ["window", "next display", "next screen", "monitor", "move display", "窗口", "显示器", "屏幕"]
        }
    }
}

public enum WindowManagementService {
    public static func quartzRect(fromAppKitRect rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(
            x: rect.origin.x,
            y: primaryScreenHeight - (rect.origin.y + rect.size.height),
            width: rect.size.width,
            height: rect.size.height
        )
    }

    public static func targetFrame(
        for action: WindowManagementAction,
        currentWindowFrame: CGRect?,
        visibleFrames: [CGRect],
        currentScreenIndex: Int = 0
    ) -> CGRect {
        guard !visibleFrames.isEmpty else { return currentWindowFrame ?? .zero }
        let safeIndex = ((currentScreenIndex % visibleFrames.count) + visibleFrames.count) % visibleFrames.count
        let vf = visibleFrames[safeIndex]

        switch action {
        case .leftHalf:
            return CGRect(
                x: vf.minX,
                y: vf.minY,
                width: floor(vf.width / 2.0),
                height: vf.height
            )
        case .rightHalf:
            let halfW = floor(vf.width / 2.0)
            return CGRect(
                x: vf.minX + halfW,
                y: vf.minY,
                width: vf.width - halfW,
                height: vf.height
            )
        case .topHalf:
            return CGRect(
                x: vf.minX,
                y: vf.minY,
                width: vf.width,
                height: floor(vf.height / 2.0)
            )
        case .bottomHalf:
            let halfH = floor(vf.height / 2.0)
            return CGRect(
                x: vf.minX,
                y: vf.minY + halfH,
                width: vf.width,
                height: vf.height - halfH
            )
        case .maximize:
            return vf
        case .center:
            let width = (vf.width * 0.70).rounded()
            let height = (vf.height * 0.70).rounded()
            let x = (vf.minX + (vf.width - width) / 2.0).rounded()
            let y = (vf.minY + (vf.height - height) / 2.0).rounded()
            return CGRect(x: x, y: y, width: width, height: height)
        case .nextDisplay:
            let nextIndex = (safeIndex + 1) % visibleFrames.count
            let nextVF = visibleFrames[nextIndex]
            guard let cur = currentWindowFrame, vf.width > 0, vf.height > 0 else {
                let width = (nextVF.width * 0.70).rounded()
                let height = (nextVF.height * 0.70).rounded()
                return CGRect(
                    x: (nextVF.minX + (nextVF.width - width) / 2.0).rounded(),
                    y: (nextVF.minY + (nextVF.height - height) / 2.0).rounded(),
                    width: width,
                    height: height
                )
            }
            let relX = max(0, min(1, (cur.minX - vf.minX) / vf.width))
            let relY = max(0, min(1, (cur.minY - vf.minY) / vf.height))
            let width = min(nextVF.width, max(200, (cur.width / vf.width * nextVF.width).rounded()))
            let height = min(nextVF.height, max(160, (cur.height / vf.height * nextVF.height).rounded()))
            let x = min(nextVF.maxX - width, max(nextVF.minX, (nextVF.minX + relX * nextVF.width).rounded()))
            let y = min(nextVF.maxY - height, max(nextVF.minY, (nextVF.minY + relY * nextVF.height).rounded()))
            return CGRect(x: x, y: y, width: width, height: height)
        }
    }

    @MainActor
    public static var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    @MainActor
    public static func promptForAccessibilityPermission() {
        ClipboardDirectPasteService.shared.promptForAccessibilityPermission()
    }

    @MainActor
    @discardableResult
    public static func perform(_ action: WindowManagementAction) -> Bool {
        guard AXIsProcessTrusted() else {
            promptForAccessibilityPermission()
            return false
        }

        let myPID = ProcessInfo.processInfo.processIdentifier
        let targetPID: pid_t?
        if let front = NSWorkspace.shared.frontmostApplication,
           front.processIdentifier != myPID,
           !front.isTerminated {
            targetPID = front.processIdentifier
        } else {
            targetPID = ClipboardDirectPasteService.shared.lastExternalAppPID
        }

        guard let pid = targetPID else { return false }
        let appElement = AXUIElementCreateApplication(pid)
        guard let window = copyTargetWindow(of: appElement) else { return false }

        let screens = NSScreen.screens
        guard let primaryHeight = screens.first?.frame.height, !screens.isEmpty else {
            return false
        }
        let quartzVisibleFrames = screens.map {
            quartzRect(fromAppKitRect: $0.visibleFrame, primaryScreenHeight: primaryHeight)
        }

        let currentRect = readWindowFrame(of: window)
        let screenIndex = bestScreenIndex(for: currentRect, in: quartzVisibleFrames)
        let destination = targetFrame(
            for: action,
            currentWindowFrame: currentRect,
            visibleFrames: quartzVisibleFrames,
            currentScreenIndex: screenIndex
        )

        var size = destination.size
        var origin = destination.origin
        if let sizeVal = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, "AXSize" as CFString, sizeVal)
        }
        if let posVal = AXValueCreate(.cgPoint, &origin) {
            AXUIElementSetAttributeValue(window, "AXPosition" as CFString, posVal)
        }
        if let sizeVal = AXValueCreate(.cgSize, &size) {
            AXUIElementSetAttributeValue(window, "AXSize" as CFString, sizeVal)
        }

        _ = NSRunningApplication(processIdentifier: pid)?.activate()
        return true
    }

    private static func copyTargetWindow(of appElement: AXUIElement) -> AXUIElement? {
        for attribute in ["AXFocusedWindow", "AXMainWindow"] {
            var value: CFTypeRef?
            if AXUIElementCopyAttributeValue(appElement, attribute as CFString, &value) == .success,
               let value,
               CFGetTypeID(value) == AXUIElementGetTypeID() {
                return unsafeBitCast(value, to: AXUIElement.self)
            }
        }
        var listValue: CFTypeRef?
        if AXUIElementCopyAttributeValue(appElement, "AXWindows" as CFString, &listValue) == .success,
           let windows = listValue as? [AXUIElement],
           let first = windows.first {
            return first
        }
        return nil
    }

    private static func readWindowFrame(of window: AXUIElement) -> CGRect? {
        var posRef: CFTypeRef?
        var sizeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(window, "AXPosition" as CFString, &posRef) == .success,
              AXUIElementCopyAttributeValue(window, "AXSize" as CFString, &sizeRef) == .success,
              let posRef,
              let sizeRef,
              CFGetTypeID(posRef) == AXValueGetTypeID(),
              CFGetTypeID(sizeRef) == AXValueGetTypeID() else {
            return nil
        }

        let posAX = unsafeBitCast(posRef, to: AXValue.self)
        let sizeAX = unsafeBitCast(sizeRef, to: AXValue.self)
        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(posAX, .cgPoint, &origin),
              AXValueGetValue(sizeAX, .cgSize, &size) else {
            return nil
        }
        return CGRect(origin: origin, size: size)
    }

    private static func bestScreenIndex(for rect: CGRect?, in visibleFrames: [CGRect]) -> Int {
        guard let rect, !visibleFrames.isEmpty else { return 0 }
        var bestIndex = 0
        var bestArea: CGFloat = -1
        for (idx, frame) in visibleFrames.enumerated() {
            let intersection = rect.intersection(frame)
            if !intersection.isNull {
                let area = intersection.width * intersection.height
                if area > bestArea {
                    bestArea = area
                    bestIndex = idx
                }
            }
        }
        if bestArea > 0 {
            return bestIndex
        }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        return visibleFrames.firstIndex(where: { $0.contains(center) }) ?? 0
    }
}
