import UIKit
import WebKit

/// 一个纯粹的网页外壳：全屏 WKWebView 加载门店系统。
/// 不做原生导航，不抢网页的 UI —— 网页本身就是完整应用（PWA 那套）。
final class WebShellViewController: UIViewController {

    private var webView: WKWebView!
    private let homeURLString = "https://chehang.xlch.click"
    /// 允许在 WebView 里跳的域名（其余一律交给 Safari / 系统处理）
    private let allowedHostSuffixes = ["xlch.click", "workbuddy.cn", "tencent-cloud.com"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setUpWebView()
        loadHome()
    }

    // MARK: - 搭建

    private func setUpWebView() {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true                 // 语音、视频内联播放
        cfg.mediaTypesRequiringUserActionForPlayback = []    // 允许自动播放
        cfg.websiteDataStore = .default()                    // localStorage 持久化（台账在本机）
        cfg.defaultWebpagePreferences.allowsContentJavaScript = true

        // 注入 viewport-fit=cover，让网页自己处理刘海和底部安全区
        let js = """
        (function(){
          var m = document.querySelector('meta[name=viewport]');
          if (!m) { m = document.createElement('meta'); m.name = 'viewport'; document.head.appendChild(m); }
          if (m.content.indexOf('viewport-fit') < 0) m.content += ', viewport-fit=cover';
        })();
        """
        let script = WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        cfg.userContentController.addUserScript(script)

        let wv = WKWebView(frame: view.bounds, configuration: cfg)
        wv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        wv.navigationDelegate = self
        wv.uiDelegate = self
        wv.isOpaque = false
        wv.backgroundColor = .systemBackground
        wv.scrollView.bounces = true
        wv.scrollView.contentInsetAdjustmentBehavior = .never   // 全屏，安全区交给网页
        wv.allowsBackForwardNavigationGestures = true
        wv.scrollView.keyboardDismissMode = .interactive
        view.addSubview(wv)
        webView = wv
    }

    private func loadHome() {
        guard let url = URL(string: homeURLString) else { return }
        var req = URLRequest(url: url)
        req.cachePolicy = .useProtocolCachePolicy
        req.timeoutInterval = 30
        webView.load(req)
    }

    // MARK: - 链接拦截

    private func shouldOpenInside(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        return allowedHostSuffixes.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private func openExternally(_ url: URL) {
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}

// MARK: - WKNavigationDelegate

extension WebShellViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow); return
        }
        let scheme = (url.scheme ?? "").lowercased()

        // 电话 / 邮件 / 短信等系统协议交给系统
        if ["tel", "mailto", "sms", "itms-apps"].contains(scheme) {
            openExternally(url)
            decisionHandler(.cancel); return
        }
        guard scheme == "http" || scheme == "https" else {
            decisionHandler(.cancel); return
        }

        // 用户主动点开的外站链接，用 Safari 打开（微信支付回跳等场景依赖这一点）
        if navigationAction.navigationType == .linkActivated && !shouldOpenInside(url) {
            openExternally(url)
            decisionHandler(.cancel); return
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // 页面加载完成后隐藏系统启动图之外的残留白屏
        webView.isOpaque = true
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        showRetry(error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showRetry(error)
    }

    private func showRetry(_ error: Error) {
        // 只在「真正连不上」时提示，取消类错误忽略
        let ns = error as NSError
        if ns.code == NSURLErrorCancelled { return }
        guard presentedViewController == nil else { return }

        let alert = UIAlertController(
            title: "连不上门店服务",
            message: "请检查网络，或确认店里那台电脑和隧道在运行。\n\n\(ns.localizedDescription)",
            preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "重试", style: .default) { [weak self] _ in
            self?.loadHome()
        })
        alert.addAction(UIAlertAction(title: "取消", style: .cancel, handler: nil))
        present(alert, animated: true)
    }
}

// MARK: - WKUIDelegate

extension WebShellViewController: WKUIDelegate {

    /// target="_blank" 之类的弹窗：同一站内就地打开，站外交给系统
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            if shouldOpenInside(url) {
                webView.load(URLRequest(url: url))
            } else {
                openExternally(url)
            }
        }
        return nil
    }

    /// 网页里的 alert / confirm / prompt（老代码可能有）
    func webView(_ webView: WKWebView,
                 runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "好", style: .default) { _ in completionHandler() })
        present(a, animated: true)
    }

    func webView(_ webView: WKWebView,
                 runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "确定", style: .default) { _ in completionHandler(true) })
        present(a, animated: true)
    }
}
