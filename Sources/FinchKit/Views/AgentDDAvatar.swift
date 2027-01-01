import AppKit
import SwiftUI
import WebKit

struct AgentDDAvatar: View {
    let expression: AgentDDExpression
    let size: CGFloat
    var glowing = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var liveReady = false

    var body: some View {
        ZStack(alignment: .bottom) {
            if glowing {
                Ellipse()
                    .fill(expression.tint.opacity(0.24))
                    .frame(width: size * 0.61, height: size * 0.10)
                    .blur(radius: size * 0.085)
                    .offset(y: -size * 0.12)
            }
            if !glowing || reduceMotion || !liveReady {
                if let portrait = AssistantPortraits.images[expression] {
                    Image(nsImage: portrait)
                        .resizable()
                        .scaledToFit()
                        .frame(width: size, height: size)
                        .id(expression)
                        .transition(reduceMotion ? .identity : .opacity)
                }
            }
            // Keep one live renderer in the Agents card. Small list and feedback icons use the original portraits.
            if glowing && !reduceMotion {
                FinchAssistantRenderer(expression: expression, liveReady: $liveReady)
            }
        }
        .frame(width: size, height: size)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.35), value: expression)
        .onChange(of: reduceMotion) { _, _ in liveReady = false }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

@MainActor
private enum AssistantPortraits {
    static let images = Dictionary(uniqueKeysWithValues: AgentDDExpression.allCases.compactMap { expression in
        Bundle.module.url(forResource: expression.resourceName, withExtension: "webp", subdirectory: "AgentDD")
            .flatMap(NSImage.init(contentsOf:))
            .map { (expression, $0) }
    })
}

private struct FinchAssistantRenderer: NSViewRepresentable {
    let expression: AgentDDExpression
    @Binding var liveReady: Bool

    func makeCoordinator() -> Coordinator { Coordinator(ready: $liveReady) }

    func makeNSView(context: Context) -> AssistantWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .nonPersistent()
        configuration.userContentController.add(context.coordinator, name: "assistantFrame")
        let view = AssistantWebView(frame: .zero, configuration: configuration)
        view.setValue(false, forKey: "drawsBackground")
        view.underPageBackgroundColor = .clear
        view.navigationDelegate = context.coordinator
        if let page = Bundle.module.url(forResource: "index", withExtension: "html", subdirectory: "AgentDD/Renderer") {
            view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return view
    }

    func updateNSView(_ view: AssistantWebView, context: Context) {
        context.coordinator.setExpression(expression.rawValue, in: view)
    }

    static func dismantleNSView(_ view: AssistantWebView, coordinator: Coordinator) {
        view.navigationDelegate = nil
        view.configuration.userContentController.removeScriptMessageHandler(forName: "assistantFrame")
        view.stopLoading()
    }

    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        private let ready: Binding<Bool>
        private var expression: Int?
        private var pageLoaded = false

        init(ready: Binding<Bool>) { self.ready = ready }

        func setExpression(_ expression: Int, in view: WKWebView) {
            guard self.expression != expression else { return }
            self.expression = expression
            sendExpression(to: view)
        }

        func webView(_ view: WKWebView, didFinish navigation: WKNavigation!) {
            pageLoaded = true
            sendExpression(to: view)
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let isReady = message.body as? Bool else { return }
            ready.wrappedValue = isReady
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            pageLoaded = false
            ready.wrappedValue = false
        }

        private func sendExpression(to view: WKWebView) {
            guard pageLoaded, let expression else { return }
            view.evaluateJavaScript("window.setFinchAssistantExpression(\(expression))")
        }
    }
}

private final class AssistantWebView: WKWebView {
    override var isOpaque: Bool { false }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}
