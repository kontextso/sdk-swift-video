import Foundation

/// Which links an ad may open, and opening them: the click-through of an `ad.click`, the target of an `ad.open`
/// (the AdChoices page), a navigation the page could not report.
///
/// Web, App Store and app deep links open, the host app's own included: which links an ad may carry is the ad
/// server's decision. Refused: the schemes that call, message or install something without a page in between,
/// and the ones that lead nowhere a viewer could go (`refusedSchemes`).
///
/// Each target goes where its `LinkRoute` says, and the fallback the same way when the first opened nothing:
/// ```
/// refused             nothing opens
/// .app, .store        UIApplication.open: the app it names, the App Store app
/// .web                the app that claims it (universal links only), else the ad's in-app browser,
///                     else Safari (no view controller could present the browser)
/// ```
/// The App Store sheet of an app-install ad's signed click comes before all of this (`VideoAd.openClick`).
@MainActor
enum LinkOpener {
    /// Schemes a tap never opens, whatever the page says. The URL comes from whoever bought the ad, and
    /// `UIApplication.open` hands it to the app registered for it: these call, message or install something
    /// without a page in between (`tel:`, `sms:`, `facetime:`, a shortcut), or lead nowhere a viewer could go:
    /// `intent:` is an Android launch link with no meaning on iOS, and `javascript:`, `data:`, `file:`, `blob:`
    /// and `about:` would run or load in place. The enterprise-install and Settings schemes are refused too, by
    /// `isRefusedFamily`: their names must not be in this list.
    static let refusedSchemes: Set<String> = [
        "tel", "telprompt", "sms", "mms", "facetime", "facetime-audio", "shortcuts",
        "app-settings", "x-apple-reminderkit", "x-apple-health",
        "intent", "javascript", "data", "file", "blob", "about",
    ]

    /// A space or a control character makes a link unusable (iOS 17 would encode it and open something else).
    private static let unusableCharacters = CharacterSet.whitespacesAndNewlines.union(.controlCharacters)

    /// Schemes refused by their shape, never by name: every `itms-` scheme but the App Store's own (an enterprise
    /// app install), and every one ending in `prefs` (the Settings app).
    ///
    /// Why: a host app was rejected by App Review (guideline 2.5.2) for installing apps while the install scheme's
    /// name was in the SDK's binary only to be refused. CI checks that the names stay out of the Release build.
    private static func isRefusedFamily(_ scheme: String) -> Bool {
        (scheme.hasPrefix("itms-") && !LinkRoute.storeSchemes.contains(scheme)) || scheme.hasSuffix("prefs")
    }

    /// A link that may open: one with a scheme that is not refused.
    static func isAllowed(_ target: URL) -> Bool {
        guard let scheme = target.scheme?.lowercased() else { return false }
        return !refusedSchemes.contains(scheme) && !isRefusedFamily(scheme)
    }

    /// A link the page sent, if usable: no space or control character, and a host for a web link, as on Android.
    /// A click-through may carry a beacon macro (`[KONTEXT_FIREID]`): its brackets are percent-encoded first, or
    /// `URL(string:)` refuses the string (iOS 16) or re-encodes the whole of it (iOS 17); the tracker reads the
    /// encoded form.
    static func url(_ raw: String) -> URL? {
        guard !raw.unicodeScalars.contains(where: unusableCharacters.contains), let url = URL(string: TrackingMacros.encodingBrackets(raw)) else { return nil }
        if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https", url.host?.isEmpty ?? true { return nil }
        return url
    }

    /// Opens `url`, else `fallback` when the first cannot be opened (an app that is not installed) or may not
    /// be; a web link in `browser` when no app claims it. `completion` says whether one of them opened.
    static func open(_ url: URL, fallback: URL?, browser: InAppBrowser, completion: @escaping @MainActor (Bool) -> Void = { _ in }) {
        openOne(url, browser: browser) { opened in
            guard !opened, let fallback else { return completion(opened) }
            openOne(fallback, browser: browser, completion: completion)
        }
    }

    private static func openOne(_ url: URL, browser: InAppBrowser, completion: @escaping @MainActor (Bool) -> Void) {
        guard isAllowed(url) else {
            Logger.warning("the link \(url.absoluteString) is not allowed to open")
            return completion(false)
        }
        switch LinkRoute(url) {
        case .app, .store:
            Environment.openURL(url, completion)
        case .web:
            Environment.openUniversalLink(url) { opened in
                if opened || browser.open(url) { return completion(true) }
                Logger.warning("the in-app browser could not be presented; \(url.absoluteString) opens outside the app")
                Environment.openURL(url, completion)
            }
        }
    }
}
