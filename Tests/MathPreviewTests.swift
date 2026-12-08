import XCTest
import WebKit
@testable import ClockworkCalc

@MainActor final class MathPreviewTests: XCTestCase {
    private final class Navigation: NSObject, WKNavigationDelegate {
        let loaded: XCTestExpectation
        init(_ loaded: XCTestExpectation) { self.loaded = loaded }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { loaded.fulfill() }
    }
    func testLongAndTallPreviewsFitAfterResizeAndFontLoad() async throws {
        let loaded = expectation(description: "Math renderer loaded")
        let navigation = Navigation(loaded)
        let view = WKWebView(frame: CGRect(x: 0, y: 0, width: 240, height: 90))
        view.navigationDelegate = navigation
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let host = UIWindow(windowScene: scene)
        host.rootViewController = UIViewController()
        host.makeKeyAndVisible()
        host.rootViewController?.view.addSubview(view)
        defer { host.isHidden = true }
        let url = try XCTUnwrap(Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Math"))
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        await fulfillment(of: [loaded], timeout: 15)
        let expressions = [
            #"\frac{\frac{1}{x+1}}{\sqrt{1+\frac{x^2}{x^3+1}}}"#,
            #"y=\left(1-\frac{x}{50}\right)\frac{101MC}{1-\left(\frac{x}{120}\right)^n}+\frac{\alpha_1+\beta_2+\gamma_3+\delta_4}{1+x^2}"#
        ]
        for expression in expressions {
            for width in [240.0, 500.0, 180.0] {
                view.frame.size = CGSize(width: width, height: 90)
                view.layoutIfNeeded()
                let result: Any = try await withCheckedThrowingContinuation { continuation in
                    view.callAsyncJavaScript("""
                    window.showCalculation(input, '', false, true);
                    await document.fonts.ready;
                    await new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(resolve)));
                    const r = document.querySelector('#input .katex-html').getBoundingClientRect();
                    return JSON.stringify({left:r.left, top:r.top, right:r.right, bottom:r.bottom, width:innerWidth, height:innerHeight});
                    """, arguments: ["input": expression], in: nil, in: .page) { result in
                        continuation.resume(with: result)
                    }
                }
                let json = try XCTUnwrap(result as? String, "Unexpected renderer result: \(String(describing: result))")
                let bounds = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Double], json)
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(bounds["left"]), 9)
                XCTAssertGreaterThanOrEqual(try XCTUnwrap(bounds["top"]), 9)
                XCTAssertLessThanOrEqual(try XCTUnwrap(bounds["right"]), try XCTUnwrap(bounds["width"])-9)
                XCTAssertLessThanOrEqual(try XCTUnwrap(bounds["bottom"]), try XCTUnwrap(bounds["height"])-9)
            }
        }
        withExtendedLifetime(navigation) {}
    }
}
