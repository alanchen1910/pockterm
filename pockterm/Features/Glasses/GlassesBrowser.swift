import SwiftUI
import WebKit

/// One private browser per glasses workspace. The same web view moves to
/// the phone for native input, so neither cookies nor forms need copying.
@MainActor @Observable
final class GlassesBrowser: NSObject, WKNavigationDelegate {
    static let shared = GlassesBrowser()
    let web: WKWebView
    var address = ""
    var message: String?
    var title = ""
    var editing = false
    var onPhone = false
    var split = true
    var fraction = 0.5
    var loading = false
    var hasPage = false
    var host = ""
    var canBack = false
    var canForward = false

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.defaultWebpagePreferences.preferredContentMode = .desktop
        web = WKWebView(frame: .zero, configuration: config)
        super.init()
        web.navigationDelegate = self
        web.scrollView.contentInsetAdjustmentBehavior = .never
    }

    func submit() {
        guard let url = BrowserAddress.resolve(address) else {
            message = "Enter a website address, such as example.com."
            return
        }
        split = true
        message = nil
        loading = true
        web.load(URLRequest(url: url))
    }

    func updateLocation() {
        host = web.url?.host ?? ""
        title = web.title ?? ""
        if !editing { address = web.url?.absoluteString ?? "" }
        canBack = web.canGoBack
        canForward = web.canGoForward
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        loading = true
        message = nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        hasPage = true
        updateLocation()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loading = false
        updateLocation()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        failed(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        failed(error)
    }

    private func failed(_ error: Error) {
        if (error as NSError).code == NSURLErrorCancelled { return }
        message = error.localizedDescription
        loading = false
    }

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        if action.targetFrame?.isMainFrame == false { return .allow }
        guard let url = action.request.url, BrowserAddress.allowed(url) else {
            loading = false
            message = "Only web links can open here."
            return .cancel
        }
        if action.targetFrame == nil {
            if action.navigationType == .linkActivated { web.load(action.request) }
            return .cancel
        }
        return .allow
    }

    func scroll(_ lines: Int) {
        let scroll = web.scrollView
        let bottom = max(0, scroll.contentSize.height - scroll.bounds.height)
        scroll.contentOffset.y = min(bottom, max(0, scroll.contentOffset.y - CGFloat(lines) * 42))
    }

    /// The external scene receives no UIKit touches. Resolve simple clicks
    /// in WebKit's isolated world. Forms and frames use native phone input.
    func click(at point: CGPoint) {
        guard web.bounds.width > 0, web.bounds.height > 0, !onPhone else { return }
        let args = ["x": point.x / web.bounds.width, "y": point.y / web.bounds.height]
        let script = """
            const node = document.elementFromPoint(x * innerWidth, y * innerHeight);
            if (!node) return false;
            if (node.isContentEditable || node.closest('input, textarea, select, iframe, label'))
                return true;
            const target = node.closest('a,button,summary,[role="button"]') || node;
            if (typeof target.click === "function") target.click();
            return false;
            """
        Task {
            let result = try? await web.callAsyncJavaScript(script, arguments: args, in: nil, contentWorld: .defaultClient)
            if result as? Bool == true { requestPhone() }
        }
    }

    func requestPhone(forms: Bool = true) {
        GlassesScreenKeyboard.shared.isUp = false
        NotificationCenter.default.post(name: .openGlassesBrowser, object: forms)
    }
}

extension Notification.Name {
    static let openGlassesBrowser = Notification.Name("pockterm.openGlassesBrowser")
}

struct BrowserSurface: UIViewRepresentable {
    let browser: GlassesBrowser

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        let web = browser.web
        web.removeFromSuperview()
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.frame = container.bounds
        container.addSubview(web)
        return container
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}

struct GlassesBrowserPane: View {
    let browser: GlassesBrowser
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "globe").foregroundStyle(.mint)
                Text(browser.editing ? browser.address : (browser.host.isEmpty ? "Browser" : browser.host))
                    .font(.system(size: 18, weight: .semibold))
                    .lineLimit(1).truncationMode(.middle)
                if !browser.editing {
                    Text(browser.title).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if browser.loading { ProgressView() }
                Image(systemName: "iphone")
                Text("Web  ⌘L").bold()
            }
            .padding(.horizontal, 18).frame(height: 48)
            .background(Color(white: 0.12))
            if let message = browser.message {
                Text(message).foregroundStyle(.orange).padding(8)
            }
            if browser.hasPage && !browser.onPhone {
                BrowserSurface(browser: browser)
            } else {
                VStack(spacing: 16) {
                    Image(systemName: browser.onPhone ? "iphone" : "rectangle.split.2x1")
                        .font(.system(size: 44)).foregroundStyle(.mint)
                    Text(browser.onPhone ? "Browsing on iPhone" : "Open a website")
                        .font(.title2.bold())
                    Text(browser.onPhone ? "Choose Trackpad to bring the page back." :
                        "Choose Web on your iPhone and enter an address.")
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(Color(red: 0.045, green: 0.065, blue: 0.08))
        .environment(\.colorScheme, .dark)
    }
}

struct PhoneBrowserControls: View {
    @Bindable var browser: GlassesBrowser
    let done: () -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                TextField("Website address", text: $browser.address)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .keyboardType(.URL)
                    .submitLabel(.go)
                    .focused($focused)
                    .onChange(of: focused) { browser.editing = focused }
                    .onSubmit { go() }
                if !browser.address.isEmpty {
                    Button("Clear", systemImage: "xmark.circle.fill") {
                        browser.address = ""
                        focused = true
                    }.labelStyle(.iconOnly)
                }
                Button("Go", action: go).buttonStyle(.borderedProminent)
            }
            HStack {
                Button("Back", systemImage: "chevron.left") { browser.web.goBack() }
                    .disabled(!browser.canBack)
                Button("Forward", systemImage: "chevron.right") { browser.web.goForward() }
                    .disabled(!browser.canForward)
                Button("Reload", systemImage: "arrow.clockwise") { browser.web.reload() }
                    .disabled(!browser.hasPage)
                Spacer()
                Button(browser.onPhone ? "Show in glasses" : "Use on phone") {
                    focused = false
                    browser.onPhone.toggle()
                }.labelStyle(.titleOnly).disabled(!browser.hasPage || !browser.split)
            }
            .labelStyle(.iconOnly).buttonStyle(.bordered)
            if let message = browser.message {
                Text(message).font(.footnote).foregroundStyle(.orange)
            }
            if browser.onPhone && browser.hasPage {
                BrowserSurface(browser: browser)
            } else {
                Toggle("Split screen", isOn: $browser.split)
                if browser.split {
                    HStack {
                        Image(systemName: "terminal")
                        Slider(value: $browser.fraction, in: 0.3...0.7, step: 0.05)
                            .accessibilityLabel("Terminal width")
                        Image(systemName: "globe")
                    }
                    Text("Use Trackpad to scroll and follow links. For forms, choose Use on phone.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 14)
        .onAppear {
            GlassesMouseInput.shared.usingPhoneBrowser = true
            GlassesScreenKeyboard.shared.isUp = false
            focused = !browser.onPhone
        }
        .background {
            Button("Return to terminal", action: done)
                .keyboardShortcut(.escape, modifiers: [])
                .hidden()
        }
        .onDisappear {
            GlassesMouseInput.shared.usingPhoneBrowser = false
            browser.editing = false
            browser.onPhone = false
        }
    }

    private func go() {
        focused = false
        browser.editing = false
        browser.onPhone = false
        browser.submit()
        if browser.message == nil { done() }
    }
}
