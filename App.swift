import Cocoa
import WebKit

final class DropWebView: WKWebView {
    private let imageExts = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff", "webp", "bmp"]

    override func registerForDraggedTypes(_ newTypes: [NSPasteboard.PasteboardType]) {
        super.registerForDraggedTypes(newTypes + [.fileURL])
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard sender.draggingPasteboard.types?.contains(.fileURL) == true else {
            return super.draggingEntered(sender)
        }
        evaluateJavaScript("document.getElementById('drop')?.classList.add('drag')")
        return .copy
    }

    override func draggingExited(_ sender: NSDraggingInfo?) {
        evaluateJavaScript("document.getElementById('drop')?.classList.remove('drag')")
        super.draggingExited(sender)
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        evaluateJavaScript("document.getElementById('drop')?.classList.remove('drag')")
        guard let urls = sender.draggingPasteboard.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty else { return false }
        DispatchQueue.global(qos: .userInitiated).async {
            let files: [[String: String]] = urls.compactMap { url in
                guard self.imageExts.contains(url.pathExtension.lowercased()),
                      let data = try? Data(contentsOf: url) else { return nil }
                return ["name": url.lastPathComponent, "data": data.base64EncodedString()]
            }
            guard !files.isEmpty,
                  let json = try? JSONSerialization.data(withJSONObject: files),
                  let arg = String(data: json, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self.evaluateJavaScript("window.__addNativeFiles && window.__addNativeFiles(\(arg))")
            }
        }
        return true
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKScriptMessageHandler {
    private var window: NSWindow!
    private var webView: DropWebView!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)

        let rect = NSRect(x: 0, y: 0, width: 1320, height: 880)
        window = NSWindow(
            contentRect: rect,
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.title = "watermark"
        window.minSize = NSSize(width: 920, height: 620)
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        let config = WKWebViewConfiguration()
        config.preferences.setValue(true, forKey: "allowFileAccessFromFileURLs")
        config.userContentController.add(self, name: "saveFile")
        webView = DropWebView(frame: window.contentView!.bounds, configuration: config)
        webView.registerForDraggedTypes([.fileURL])
        webView.autoresizingMask = [.width, .height]
        webView.uiDelegate = self
        window.contentView!.addSubview(webView)

        if let html = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(html, allowingReadAccessTo: Bundle.main.bundleURL)
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }

    // <input type="file"> 弹出原生文件选择面板
    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.begin { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }
    }

    // 接收 JS 导出的图片，保存到「下载」目录，重名自动加序号
    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard let dict = message.body as? [String: Any],
              let name = dict["name"] as? String,
              let data = dict["data"] as? String,
              let imageData = Data(base64Encoded: data) else { return }
        let dir = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first!
        let base = (name as NSString).deletingPathExtension
        let ext = (name as NSString).pathExtension
        var dest = dir.appendingPathComponent(name)
        var i = 1
        while FileManager.default.fileExists(atPath: dest.path) {
            dest = dir.appendingPathComponent("\(base)_\(i).\(ext)")
            i += 1
        }
        try? imageData.write(to: dest)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
