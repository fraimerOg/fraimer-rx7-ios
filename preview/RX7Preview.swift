import SwiftUI
import WebKit

@main struct RX7PreviewApp: App {
    var body: some Scene {
        WindowGroup {
            PreviewWebView()
                .preferredColorScheme(.dark)
                .background(Color.black)
        }
    }
}

struct PreviewWebView: UIViewRepresentable {
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .black
        view.scrollView.backgroundColor = .black
        if let url = Bundle.main.url(forResource: "index", withExtension: "html") {
            view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        } else {
            view.loadHTMLString("<body style='background:#000;color:#fff'>No se encontró la vista previa.</body>", baseURL: nil)
        }
        return view
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
