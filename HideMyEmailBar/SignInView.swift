//
//  SignInView.swift
//  HideMyEmailBar
//
//  Created by Ali Alhusseini on 2026-12-18.
//

import SwiftUI
import WebKit

/// Opens and closes the sign-in window.
final class SignInWindowController {
    static let shared = SignInWindowController()
    private var window: NSWindow?

    func show(onSignedIn: @escaping ([HTTPCookie]) -> Void) {
        if window == nil {
            let view = ICloudWebView { [weak self] cookies in
                self?.close()
                onSignedIn(cookies)
            }
            .frame(minWidth: 480, minHeight: 640)

            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Sign In to iCloud"
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()   // agent apps don't come to the front on their own
    }

    func close() {
        window?.close()
        window = nil
    }
}

/// Wraps WKWebView (an AppKit view) so SwiftUI can use it.
struct ICloudWebView: NSViewRepresentable {
    let onSignedIn: ([HTTPCookie]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSignedIn: onSignedIn)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        // A fresh, in-memory browser profile for each sign-in.
        configuration.websiteDataStore = .nonPersistent()

        let webView = WKWebView(frame: .zero, configuration: configuration)
        // iCloud.com may reject browsers it doesn't recognise, so present as Safari.
        webView.customUserAgent = ICloudClient.userAgent
        configuration.websiteDataStore.httpCookieStore.add(context.coordinator)
        webView.load(URLRequest(url: URL(string: "https://www.icloud.com/")!))
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKHTTPCookieStoreObserver {
        private let onSignedIn: ([HTTPCookie]) -> Void
        private var finished = false

        init(onSignedIn: @escaping ([HTTPCookie]) -> Void) {
            self.onSignedIn = onSignedIn
        }

        func cookiesDidChange(in cookieStore: WKHTTPCookieStore) {
            Task {
                let cookies = await cookieStore.allCookies()
                // Check `finished` after the await, not before: this method can fire
                // several times in a row, and another call may have finished while
                // this one was waiting.
                guard !finished,
                      cookies.contains(where: { $0.name == "X-APPLE-WEBAUTH-TOKEN" })
                else { return }
                finished = true

                // Give iCloud.com a moment to set its remaining session cookies.
                try? await Task.sleep(for: .seconds(1))
                let all = await cookieStore.allCookies()
                onSignedIn(all.filter { $0.domain.hasSuffix("icloud.com") })
            }
        }
    }
}
