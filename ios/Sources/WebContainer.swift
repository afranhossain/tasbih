import SwiftUI
import UIKit
import WebKit

/// Serves the bundled offline web app from the app:// scheme so that localStorage
/// persists between launches (file:// origins are not reliable in WKWebView).
final class BundleSchemeHandler: NSObject, WKURLSchemeHandler {
    private let root: URL

    override init() {
        #if SWIFT_PACKAGE
        let bundle = Bundle.module   // xtool / SwiftPM build
        #else
        let bundle = Bundle.main     // Xcode build
        #endif
        self.root = bundle.resourceURL!.appendingPathComponent("Web", isDirectory: true)
        super.init()
    }

    private static let mime: [String: String] = [
        "html": "text/html; charset=utf-8",
        "css": "text/css; charset=utf-8",
        "js": "text/javascript; charset=utf-8",
        "png": "image/png",
        "svg": "image/svg+xml",
        "woff2": "font/woff2",
        "json": "application/json",
        "webmanifest": "application/manifest+json",
    ]

    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        var path = url.path
        if path.isEmpty || path == "/" { path = "/index.html" }
        // Block path traversal out of the Web folder.
        let fileURL = root.appendingPathComponent(String(path.dropFirst())).standardizedFileURL
        guard fileURL.path.hasPrefix(root.standardizedFileURL.path),
              let data = try? Data(contentsOf: fileURL) else {
            let resp = HTTPURLResponse(url: url, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: nil)!
            task.didReceive(resp)
            task.didFinish()
            return
        }
        let type = Self.mime[fileURL.pathExtension.lowercased()] ?? "application/octet-stream"
        let resp = HTTPURLResponse(
            url: url,
            statusCode: 200,
            httpVersion: "HTTP/1.1",
            headerFields: [
                "Content-Type": type,
                "Content-Length": String(data.count),
                "Cache-Control": "no-cache",
            ]
        )!
        task.didReceive(resp)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}
}

/// Real iPhone haptics for the web page (iOS Safari has no vibrate API).
final class HapticHandler: NSObject, WKScriptMessageHandler {
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)
    private let notify = UINotificationFeedbackGenerator()

    func prepare() {
        light.prepare(); medium.prepare(); heavy.prepare(); notify.prepare()
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let kind = message.body as? String else { return }
        switch kind {
        case "light":
            light.impactOccurred(); light.prepare()
        case "medium":
            medium.impactOccurred(); medium.prepare()
        case "success":
            notify.notificationOccurred(.success); notify.prepare()
        case "finish":
            notify.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.28) { [heavy] in
                heavy.impactOccurred()
            }
        default:
            break
        }
    }
}

struct WebContainer: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(BundleSchemeHandler(), forURLScheme: "app")
        let haptics = HapticHandler()
        haptics.prepare()
        config.userContentController.add(haptics, name: "haptic")
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // Tell the page it is running inside the native app, and which link to share.
        let js = """
        window.TASBIH_NATIVE = true;
        window.TASBIH_SHARE_URL = 'https://tasbih-pages.pages.dev';
        """
        config.userContentController.addUserScript(
            WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )

        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = UIColor(red: 6 / 255, green: 26 / 255, blue: 24 / 255, alpha: 1)
        web.scrollView.backgroundColor = web.backgroundColor
        web.scrollView.contentInsetAdjustmentBehavior = .never   // page handles safe areas itself
        web.scrollView.bounces = false
        web.scrollView.isScrollEnabled = false
        web.scrollView.showsVerticalScrollIndicator = false
        web.scrollView.showsHorizontalScrollIndicator = false
        web.scrollView.pinchGestureRecognizer?.isEnabled = false  // no zoom: feels like an app
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = false
        if #available(iOS 16.4, *) { web.isInspectable = true }

        // Keep the screen on while counting.
        UIApplication.shared.isIdleTimerDisabled = true

        web.load(URLRequest(url: URL(string: "app://local/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
