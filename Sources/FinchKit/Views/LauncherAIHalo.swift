import SwiftUI

struct LauncherAIResponseLayout: Equatable {
    var isWaiting: Bool
    var bodyHeight: CGFloat

    var size: CGSize {
        // Keep the search field, category strip, and footer anchored as the answer grows.
        if isWaiting { return CGSize(width: 600, height: 210) }
        let steppedHeight = (bodyHeight / 12).rounded(.up) * 12
        return CGSize(width: 600, height: min(456, max(222, steppedHeight + 178)))
    }
}
