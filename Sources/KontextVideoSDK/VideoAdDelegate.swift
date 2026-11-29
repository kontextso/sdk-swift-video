/// The moments of an ad on screen, delivered on the main actor. Every method has an empty default, so
/// implement the ones you need. The delegate is held weakly, as UIKit's delegates are.
///
/// Nothing is delivered before `show`: an ad that can no longer be shown says so when `load()` or `show`
/// throws. `show` either throws, and nothing happened, or the show is accepted: an overlay or
/// pause ad is on screen when it returns (an image or HTML creative's impression may even arrive inside
/// `show(in:)`); a linear ad has asked UIKit to present it, which can still fail, as `didFail` then says.
/// After that: the impression (at most once, maybe never) and any interactions; then exactly one terminal
/// `videoAd(_:didEnd:)`, whoever ended it (the viewer, the creative, the system, or the app with `dismiss()`
/// or `destroy()`). There is no "did show" callback: `show` returning is that signal.
///
/// Put the clean-up after an ad in `didEnd`, and decide playback there from the format, the reason and
/// whether that content is still current: a linear ad's end is normally where the content resumes; a
/// pause ad closed with ✕ (`.closed`) leaves the content paused, Resume (`.resumed`) means play; after
/// `.interrupted`, read your player's state before acting: with a tracked player the content playing again
/// ends a pause ad that way, but so do its view leaving the window and the view becoming too small, with the
/// content still paused. After `.destroyed` the viewer has usually left. `didEnd` is delivered once: for an overlay or pause ad
/// synchronously, even from inside your own `dismiss()` or `destroy()` call; for a linear ad once its
/// dismissal finished (the usual meaning of a full-screen ad's "dismissed"), so the next screen can be presented
/// from it. Should UIKit never finish that dismissal, `didEnd` still comes after a bounded wait.
@MainActor
public protocol VideoAdDelegate: AnyObject {
    // After a successful show: the impression and interactions, in no guaranteed order; didEnd last

    /// The impression was counted: when an image or HTML creative is shown, at the first frame of the ad
    /// video for a video. It may never come: the ad can end before (skipped, dismissed, destroyed,
    /// interrupted, failed).
    func videoAdDidRecordImpression(_ ad: VideoAd)
    /// The viewer tapped the ad and the SDK took the click: it fired the click beacons and is opening the
    /// target (the URL, its fallback when the first cannot open, or the App Store sheet for an app-install
    /// ad). A web link opens in an in-app browser over your app, unless an installed app claims it; an app's
    /// link and an App Store link open that app. Your app stays in front under the browser: an overlay or pause
    /// ad stays up, its time paused, and a linear ad's video pauses until the viewer taps Done. Neither which
    /// target opened nor whether it did is reported. `click.area` says where the viewer tapped. Once per tap.
    func videoAd(_ ad: VideoAd, didClick click: VideoAd.Click)
    /// The ad broke after `show` returned: the creative failed or stalled, or UIKit never presented a
    /// linear ad (`cannotShowNow`: within 2 s of `show`, or 10 s when the controller reached a window
    /// without UIKit's confirmation). `didEnd(.failed)` follows once the ad is cleaned up (for a linear ad,
    /// after its dismissal).
    func videoAd(_ ad: VideoAd, didFail error: VideoAdError)
    /// The ad's time on screen is over. Exactly once per successful `show`.
    func videoAd(_ ad: VideoAd, didEnd reason: VideoAd.EndReason)
}

/// Empty defaults: implement only the moments you need.
public extension VideoAdDelegate {
    func videoAdDidRecordImpression(_ ad: VideoAd) {}
    func videoAd(_ ad: VideoAd, didClick click: VideoAd.Click) {}
    func videoAd(_ ad: VideoAd, didFail error: VideoAdError) {}
    func videoAd(_ ad: VideoAd, didEnd reason: VideoAd.EndReason) {}
}

extension VideoAd {
    /// A tap on the ad. A struct rather than loose parameters so fields can be added without renaming the
    /// delegate method. It carries no URL: the page's target is the advertiser's tracking link, often not
    /// what opened (a fallback, the App Store sheet), and the SDK has already opened it.
    public struct Click: Sendable, Equatable {
        /// Where the viewer tapped.
        public enum Area: Sendable, Equatable {
            /// The creative itself: the image, the video, the card.
            case creative
            /// A linear ad's end card, after the video completed.
            case endCard
            /// A label of the page's own (`cta`, `logo`, ...), passed through unchanged.
            case other(String)

            /// The area in a debug event: `creative`, `endCard`, or the page's own label.
            var reportName: String {
                switch self {
                case .creative: return "creative"
                case .endCard: return "endCard"
                case .other(let label): return label
                }
            }

            /// From the page's `area`: absent is the creative.
            init(_ raw: String?) {
                switch raw {
                case nil, "creative": self = .creative
                case "endCard": self = .endCard
                case let label?: self = .other(label)
                }
            }
        }

        /// Where the viewer tapped.
        public let area: Area

        /// For your own tests, such as calling your `didClick` handling directly: the SDK makes the clicks
        /// of real ads from the page's events.
        public init(area: Area) {
            self.area = area
        }
    }

    /// How an ad on screen ended: who or what took it off the screen. Whether the creative ran to its
    /// end is a separate fact, `isCompleted`, so the same gesture gives the same reason in every format:
    /// a linear ad whose end card the viewer closes is `.closed`, with `isCompleted == true` when the video ran
    /// to its end and `false` when the viewer skipped it.
    public enum EndReason: Sendable, Equatable {
        /// The ad ended by itself, nobody touched it: an overlay's `duration` elapsed and the SDK removed
        /// it; a linear ad without an end card ended after its video completed.
        case completed
        /// A linear ad left before its video ended, with no end card shown. A tap on Skip is not this: it
        /// shows the end card, and closing that is `.closed`.
        case skipped
        /// The viewer tapped the ad's close control: an overlay's or pause card's ✕ (a pause ad's ✕ leaves
        /// the content paused; Resume is `.resumed`), or a linear ad's end card ✕, after the video completed or after a Skip.
        case closed
        /// The viewer tapped Resume on a full-screen pause ad.
        case resumed
        /// The ad broke after `show` returned: the creative failed or stalled, or UIKit never presented a
        /// linear ad; `didFail` came first.
        case failed
        /// The presentation disappeared for a reason the SDK did not cause: the presenting view controller
        /// was dismissed under a linear ad, the view holding an overlay or pause ad left the window (the
        /// app navigated away without `dismiss()`), the app presented another view controller over the one holding
        /// that view (a sheet or a full-screen cover; not an alert or a popover), or that view stayed too small for
        /// the ad for half a second (it shrank or rotated). A view that left is noticed within about two measuring
        /// intervals (0.5 s), a presented controller within one (0.25 s). For an overlay
        /// with a player tracked by `track(_:)`, also the content pausing (a pause in the background counts
        /// only if the content is still paused a second after the app's return), ending or moving to another item; for a
        /// pause ad with a tracked player, the content playing again, resumed from anywhere (Resume tapped on
        /// the ad is `.resumed`). The reason alone does not say which: a pause ad ending this way may leave the
        /// content playing or still paused, so check the player before resuming or pausing it.
        case interrupted
        /// The app called `dismiss()`.
        case dismissed
        /// The app called `destroy()` on the `VideoAds` while the ad was on screen.
        case destroyed
    }
}
