import Foundation
import WebKit
import SwiftUI

struct RTCResult: Equatable {
    var publicIPs: [String]   // srflx (seen by STUN server)
    var localIPs: [String]    // host candidates (often hidden as .local)
    var stunReachable: Bool
}

/// Runs the same idea as browserleaks.com/webrtc: ask STUN servers which public IP they see.
@MainActor
final class WebRTCProbe: NSObject, WKScriptMessageHandler {
    let webView: WKWebView
    private var continuation: CheckedContinuation<RTCResult, Never>?
    private var publicIPs: [String] = []
    private var localIPs: [String] = []
    private var timeoutTask: Task<Void, Never>?

    override init() {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 2, height: 2), configuration: config)
        super.init()
        webView.configuration.userContentController.add(self, name: "rtc")
        webView.isOpaque = false
        webView.backgroundColor = .clear
    }

    private static let html = """
    <!doctype html><html><head><meta charset="utf-8"></head><body><script>
    function post(o){ try { window.webkit.messageHandlers.rtc.postMessage(o); } catch(e) {} }
    var finished = false;
    function done(){ if (finished) return; finished = true; post({done:true}); }
    async function run(){
      try {
        var pc = new RTCPeerConnection({iceServers:[
          {urls:['stun:stun.l.google.com:19302','stun:stun1.l.google.com:19302']},
          {urls:['stun:stun.cloudflare.com:3478']},
          {urls:['stun:global.stun.twilio.com:3478']}
        ]});
        pc.createDataChannel('kojam');
        pc.onicecandidate = function(e){
          if (!e.candidate || !e.candidate.candidate) { done(); return; }
          var p = e.candidate.candidate.split(' ');
          var i = p.indexOf('typ');
          post({ip: p[4] || '', type: (i >= 0 ? p[i+1] : '')});
        };
        pc.onicegatheringstatechange = function(){ if (pc.iceGatheringState === 'complete') done(); };
        var offer = await pc.createOffer();
        await pc.setLocalDescription(offer);
      } catch (err) { post({error: String(err)}); done(); }
    }
    run();
    </script></body></html>
    """

    func run(timeout: TimeInterval = 7) async -> RTCResult {
        if let c = continuation { continuation = nil; c.resume(returning: snapshot()) }
        publicIPs = []; localIPs = []
        return await withCheckedContinuation { (c: CheckedContinuation<RTCResult, Never>) in
            continuation = c
            webView.loadHTMLString(Self.html, baseURL: URL(string: "https://localhost/"))
            timeoutTask?.cancel()
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
                self?.finish()
            }
        }
    }

    private func snapshot() -> RTCResult {
        RTCResult(publicIPs: publicIPs, localIPs: localIPs, stunReachable: !publicIPs.isEmpty)
    }

    private func finish() {
        timeoutTask?.cancel()
        guard let c = continuation else { return }
        continuation = nil
        c.resume(returning: snapshot())
    }

    nonisolated func userContentController(_ userContentController: WKUserContentController,
                                           didReceive message: WKScriptMessage) {
        let body = message.body as? [String: Any] ?? [:]
        Task { @MainActor in self.handle(body) }
    }

    private func handle(_ body: [String: Any]) {
        if body["done"] != nil { finish(); return }
        guard let ip = body["ip"] as? String, !ip.isEmpty else { return }
        let type = body["type"] as? String ?? ""
        if type == "srflx" || type == "prflx" {
            if !publicIPs.contains(ip) { publicIPs.append(ip) }
        } else if type == "host" {
            if !localIPs.contains(ip) { localIPs.append(ip) }
        }
    }
}

/// Keeps the probe's web view in the window so WebKit runs it at full speed.
struct ProbeHost: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> UIView {
        let v = UIView(frame: .zero)
        v.isUserInteractionEnabled = false
        v.addSubview(webView)
        return v
    }
    func updateUIView(_ uiView: UIView, context: Context) {}
}
