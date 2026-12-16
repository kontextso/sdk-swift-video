# Changelog

## 0.4.1
### Fixed
* The SDK's binary no longer contains the name of the enterprise app install scheme (`itms-services`), nor those of the Settings app (`prefs`, `app-prefs`). The SDK never opened them: it named them in the list of links an ad may not open, and an app with the SDK was rejected by App Review under guideline 2.5.2. An ad still cannot open them; they are now refused by pattern, so every `itms-` link but the App Store's own (`itms-apps`, `itms-appss`) and every scheme ending in `prefs` is refused.

## 0.4.0
### Breaking
* `KontextVideo.User.keywords` is removed: a viewer is `id`, `email` and `emailSha256`. Drop the argument from the initializer. A video's own `Content.keywords` stay.
* `KontextVideo.User.emailHash` is renamed `emailSha256`, in the initializer (`KontextVideo.User(id:email:emailSha256:)`) and on the wire (`user.emailSha256`): the SHA-256 of the normalized address, 64 lowercase hex characters.
* `AdFormat.pauseFullscreen` is removed: there are three formats, `.overlay`, `.pause` and `.linear`. A pause ad is a card over the top or the bottom of the player, or the whole player; the server decides which for the publisher (the new `VideoAd.position` says it), and `format(.pause)` returns the one it answered. `show(in:)` shows either, and nothing else changes: the ad that is the whole player fills the view, ignores `insets`, and ends as before (Resume: `.resumed`; ✕: `.closed`; the content playing again: `.interrupted`). Replace `format(.pauseFullscreen)` with `format(.pause)`, drop the case from a switch over `AdFormat`, and resume the content on `.resumed` for any pause ad.
### Added
* `VideoAdError.NoFillReason.invalidTraffic`: the server turned the request away as invalid traffic.
* `disabled(reason:)` can say `geoRestricted`: ads are not served in the viewer's country, on `/config` or on an ads request, and the SDK stays off until the app restarts.
* `VideoAd.position` (`VideoAd.Position`: `.top`, `.bottom`, `.fullscreen`): where the server placed the ad, known before anything renders. `.fullscreen` is a pause ad that is the whole player; an overlay and a pause card say `.top` or `.bottom`; `nil` for a linear ad.
### Changed
* A `pause` ad with position `fullscreen` is valid, and `sizes` sent with it are ignored; a pause card (`top`, `bottom`) still needs its `sizes`. An answer's entry for the format `pauseFullscreen` (an older server) is an unknown format, ignored as any other.
* The example app has two pause videos, each on a page of its own: one whose pause ad is the whole player, one whose pause ad is a card.
* Ads are asked for on `/v2/preload`; before, on `/v2/video/ads`. The request and the answer are the same.
* A linear ad's Skip no longer ends the ad: the `skip` beacon fires, the page shows its end card, and closing that ends the ad with `.closed` (`isCompleted` stays `false`). `.skipped` is left for a linear ad closed before its end with no end card.
* A request the server refuses is logged with each error's `title` and `detail` (`invalid request body: video.id: …`); before, with the title alone.
* The example app's pages are named after what they show: `bottomOverlay`, `topOverlay`, `linear`, `pause`, `pauseCard`.

## 0.3.0
### Breaking
* `KontextVideo.User(id:)`: `id` is a required `String` of 1 to 256 characters (`email`, `emailHash` and `keywords` stay optional). Set `KontextVideo.shared.user` before the first ads request, a guest id the app keeps until the viewer signs in, then the account id: without a user (or with an id empty or over 256 characters), `format(_:)` throws `request(.missingUser)` (even when it holds a valid ad for the format), the new `VideoAdError.RequestFailure` case (a switch over it needs the case), and sends nothing; a debug build stops on an assertion. A COPPA request (`Regulatory(coppa: true)`) now carries the user id too (the server keeps it from buyers); it still leaves out the email and its hash, the advertising id and the IDFV.
* `VideoAds(content:labels:)` is now `VideoAds(content:page:variantId:)`. `page` names where in the app the player is, as agreed with Kontext (`"feed"`, `"episode"`); the server's configuration picks the formats that answer for it. `labels` are gone from the API and the wire.
* `KontextVideo.shared.variantID` is gone: the A/B variant is `VideoAds(content:page:variantId:)`'s `variantId`, sent as before. `page` and `variantId` are each one non-empty string of at most 128 characters; anything else stops a debug build, and a release build leaves it out of the requests.
* `Content.categories` is gone, from the API and the wire.
* `VideoAd.Price.precision` (and `Price.Precision`) is gone: the server no longer says whether a price is a clearing price or a forecast. `VideoAd.Price(value:currency:)` for your own tests.
* A fourth format, `AdFormat.pauseFullscreen`: the whole player while the content is paused, shown with `show(in:)` and ended as today's full-screen pause ad was (Resume: `.resumed`; ✕: `.closed`; the content playing again: `.interrupted`). `AdFormat.pause` is a card at the top or the bottom only: ask for `format(.pauseFullscreen)` for the full-screen one. A switch over `AdFormat` needs the new case.
### Changed
* The ads request follows the ad server's /v2 contract: no `held` (the server keeps a session's bids and re-serves an unshown one until it hears its outcome), no `labels`, no `video.categories`; `page` and `variantId` at the top level, from the `VideoAds`; `user` always, with its `id`. The debug event `ads.request` loses `held` and carries `page`.
* The next ads request of a `VideoAds` waits for its `notUsed` (a `reject()`) and `error` beacons still in flight, until each is answered or failed and for 2 s at most per request, so the server hears a bid's outcome before it answers again: `reject()` followed at once by `format()` no longer risks getting the rejected bid back (an `alreadyUsed` no-fill).
* The frame page's messages carry the ad's id as `bidId`, both ways (was `adId`); a page message is accepted only when its `bidId` is the ad's. `VideoAd.id` is the server's bid id, the same id in its beacons, error and debug reports, and support requests.
* An ad answered with a `price.precision` (an older server) still decodes: the field is ignored. A `pause` ad with position `fullscreen` is malformed now (dropped and reported as `pause:position`); a `pauseFullscreen` ad must have position `fullscreen` (otherwise dropped, `pauseFullscreen:position`), and `sizes` sent with it are ignored.
* `Content.mediaRating`'s doc says what the server does with an unset rating: unknown, not safe, so only ads that accept content of unknown rating are served. Set `.safe` when it is.
* iOS sends no network type, generation, carrier or MCC-MNC in `device.network`: the platform does not give them (unchanged, the contract's fields are optional).
### Added
* Debug events: `ad.clicked` (`area`), `ad.notUsed` (`reason`: `notUsed`, `outbid` or `destroyed`), `ad.expired` (`format`, just before `ad.invalidated`), `ad.error` (level `error`, `code`, the VAST error code, with every `error` beacon), `ads.requestFailed` (level `warning`, `failure`: `offline`, `timedOut`, `server`, `badResponse` or `missingUser`, and `httpStatus` for `server`), and `config.failed` (level `warning`, the same properties).
* The example app has no publisher token of its own (`YOUR_PUBLISHER_TOKEN`, fill in yours), sets a guest user, and uses `page` and `pauseFullscreen`.

## 0.2.2
### Fixed
* An ad is held while the SDK runs the app's code on its behalf: the player's playing state and playhead read on a player change, before another ad's show, and when an overlay frozen by a pause is rechecked after the viewer returns, and the container's safe area read when a resized view is refitted. An app whose player or view destroys the ads from one of those reads, holding no other reference to the ad, could leave the SDK reading a released ad.

## 0.2.1
### Changed
* The session id is a UUID v7 (`UUIDv7.generate()` of KontextKit 0.6.0), so sessions sort by when they began.
* Diagnostics use the ad server's names. A debug event, and an error report's history entry, carries `occurredAt` (was `createdAt`), `bidId` (was `adId`), `properties` (was `state`), and now `sessionId` and `level` too; the history is the last 30 events as they were sent. An error report's `underlying` is `cause`; `stage`, `recovery`, `batchId` and `dropped` are no longer sent. A debug batch carries `app` and `os`, as an error batch does.
* While `/config` asks for the debug log (`reportDebug`), every console line of every level is sent as the event `log`, its text uncapped as `properties.message` with every URL's query removed, whatever `Configuration.logLevel` shows; only the reporter's own lines about its batches stay in the console.
* `/config` sets how long reports and events are collected before a batch leaves: `errorBatchInterval` and `debugBatchInterval`, in milliseconds; 0 waits for nothing but a request already in flight; 100 ms when the server says nothing.

## 0.2.0

### Breaking
* `VideoAds.track(_:)` replaces `trackPlayhead(of:)` and `playheadProvider`. Pass an `AVPlayer`, or any player conformed to the new `ContentPlayer` protocol (`currentTime`, `isPlaying`, and optional `isPlayingPublisher`, `playbackSpeed`, `seekPublisher`, `contentChangedPublisher` and `currentItem`, the episode it plays, so an episode's ads are shown only in that episode). The SDK reads the playhead from it as before, and now also follows its playback. It holds an `AVPlayer` weakly, and `destroy()` or releasing the `VideoAds` drops every observer.
* An overlay lives only while the content plays, when a player is tracked:
  * The overlay ends as `.interrupted` when the content pauses (a published pause counts even if playback resumes before it is delivered), the item plays to its end (whatever `actionAtItemEnd` does; until the item plays again, the next overlay is refused), the player moves to another item, `track(_:)` is called with another player, or the tracked player is gone. A pause while the overlay's scene is not active, such as iOS pausing the player as the app goes to the background, freezes the overlay instead, and counts only if the content is still paused a second after the scene is active again.
  * The overlay's `duration` counts seconds of video while it is seen. A stall, or video played while its scene was inactive, counts nothing. An `AVPlayer`'s time jumps count nothing, and its own speed tells fast playback from a seek; a custom player tells both with `playbackSpeed` and `seekPublisher`, and otherwise a step faster than 4.25× real time is taken as a seek.
  * `show(in:)` on an overlay over paused content throws the new `VideoAdError.contentPaused`, and the ad stays ready. A pause while the overlay's view is being attached ends it before any impression.
  * Another ad's `show` first ends an overlay whose content stopped, so a pause ad shown right after `player.pause()` finds the screen free. `show` runs that app code (the overlay's `didEnd`, the player's `isPlaying`) before its own checks.
  * Without a tracked player, an overlay runs on its own time, as before.
* An episode's ads show only in that episode. A player belongs to one `VideoAds` at a time: `track(_:)` on another one lets go of it in the first, and the first one's overlay and pause ads then throw `invalidated(.contentChanged)` at `show`; so do they once the tracked `AVPlayer` plays another item than at `track`. Linear ads are not checked.
* `VideoAd.Click` no longer has `url`: `didClick` says where the viewer tapped (`area`), not what opened, as established ad SDKs do. The page's target was the advertiser's tracking link, often not what opened (a fallback, the App Store sheet), and the SDK opens it itself.
* `VideoAd.dismiss()` and `reject(_:)` no longer throw: drop the `try`. `dismiss()` on a linear ad is a programmer error (a debug build stops, a release build logs); `reject()` of an ad that was shown or already ended does nothing.
* `show(in:)` on a linear ad and `show(from:)` on an overlay or pause ad stop a debug build at the call; a release build throws `wrongShowMethod`.
* `VideoAdError.wrongPresentation` is now `wrongShowMethod`: the call (`show(in:)` or `show(from:)`) does not fit the ad's format.
* `VideoAdError.presenterUnavailable` is now `cannotShowNow`: nothing on screen can hold the ad now.
* Initialisms are cased as in Swift: `KontextVideo.variantID`, `VideoAds.lastRequestID`, `Regulatory.gppSID`. The wire keeps its names.
* `Content`, `User`, `Regulatory` and `AdFormat` are no longer `Codable` (`Content`, `User` and `Regulatory` are `Hashable` now): the wire form is the SDK's own.
* `Configuration.defaultAdServerURL` is no longer public; `adServerURL` is an optional `URL?`, `nil` for the production server.
* A destroyed `VideoAds`'s ads throw `VideoAdError.destroyed` only, never `invalidated(.destroyed)`.
* `VideoAdError.request` carries a `VideoAdError.RequestFailure` instead of an internal error: `offline` (no connection, the connection lost, the host unreachable), `timedOut`, `server(status:)` (an error status), or `badResponse` (an answer the SDK could not use). `VideoAdError` is `Equatable`, so `error == .request(.offline)` works in an app's tests. The underlying error stays in the SDK's console log.

### Added
* A COPPA request (`Regulatory(coppa: true)`) also leaves out the IDFV, besides the advertising id, the user id, the email and its hash; the install id stays.
* Every request, the SDK's own and beacons alike, follows at most 10 redirects (as the Kotlin SDK); beacons are sent by a `BeaconClient` of their own, out of `Tracker`.
* `VideoAdHost`, a SwiftUI view: set its `ad` to show a loaded ad (an overlay or pause ad where it is placed, a linear ad full screen), `nil` to dismiss it; `onEnd`, `onImpression`, `onClick`, `onShowFailed` replace the delegate.
* `KontextVideoTTSDK`, an optional product: `ads.track(ttVideoEngine:)` follows a TTSDK `TTVideoEngine`, read through its Objective-C properties, with no TTSDK dependency.
* `show(in:insets:)`: insets that keep an overlay or a pause card clear of your own controls, added to the view's safe area (`bottom: 80` puts a bottom strip 80 points above it). Kept through resizes and rotations, counted in `containerTooSmall`'s minimum; a full-screen pause ad ignores them. `show(in:)` is unchanged. Insets that leave no width or height throw `containerTooSmall` (or end a shown ad as `.interrupted` on a resize), however large.
* `VideoAds(content:labels:)`: key-values that say where the ads play, such as the viewer's stage in the series or the player's layout (`["stage": "first_episode", "layout": "fullscreen"]`). Every ads request of that `VideoAds` carries them (`labels`), fixed for its life; the server's configuration decides what they change, such as which formats it offers. They are a free format, sent as given: use the names and values Kontext gives you. The example app shows five situations this way, a full-screen pause ad among them.
* Error reports: when the server turns them on in `/config` (`reportErrors`), the SDK sends its faults (a failed request, a creative or frame page that broke, a presentation UIKit refused, an integration mistake) to `/v2/error`, as codes and ids, never personal data. New `VideoAds.lastRequestID`: quote it to Kontext when an ad or a no-fill looks wrong.
* `KontextVideo.shared.state` is public and read-only: readable at any time, for example to hide your ad UI once the server switched the SDK off.
* Public initializers for `VideoAd.Price` and `VideoAd.Click`, for your own tests.
* A `ContentPlayer` that leaves an optional member to its default (often one declared with another type) says so once on the console.
* A DocC catalog: the API reference builds with `xcodebuild docbuild`.

### Changed
* A click opens a web link in KontextKit's in-app browser over your app instead of Safari, unless an installed app claims the link (a universal link); an app's own link (`brandapp://…`) and an App Store link (`apps.apple.com`, `itunes.apple.com`, `itms-apps:`) still open that app, an app-install ad's signed click still opens the App Store sheet, and the fallback still opens when nothing opened the first. The AdChoices link opens the same way. Your app stays in front: an overlay or pause ad under the browser stays up, its duration, on-screen time and viewability paused until the viewer taps Done; a linear ad's video pauses and plays on after Done. The `click` beacon and `didClick` are unchanged.
* An ad whose `trigger` is a `window` (timed mode) is dropped and reported as malformed, as an unknown trigger kind is; its format answers as a no-fill unless another ad fills it. The SDK has no timed mode, and such an ad was shown at whatever moment the app chose.
* A video ad on screen that ended before its first frame fires the `close` beacon only when the app, an interruption, a destroy or its own time ended it, as the Kotlin SDK does; a skip or the page's own close no longer adds a second `close` after its `skip` or `close`, and an image ad never fires one in its impression's place.
* A page message may be up to 1 MB (was 64 KB).
* `show(in:)` into a view in its window with no part of it inside the window (a pager's neighbour page, a view scrolled away) throws `cannotShowNow`, and the ad stays ready, as in the Kotlin SDK; before, the show was accepted and the ad ended `.interrupted` at once, spent.
* An overlay or pause ad ends `.interrupted` when the app presents another view controller over the one holding its view, a sheet or form sheet included, as the Kotlin SDK ends one when another Activity covers the player's; before, only a full-screen cover ended it, and under a sheet its time kept counting. An alert, a popover and the App Store sheet of the ad's own click leave it up. `show(in:)` under such a presentation throws `cannotShowNow`, and the ad stays ready. A linear ad covered by a presentation still waits for it to go.
* `/config` is sent once, with no retry, like every other request; a retry policy comes later. After a failure the SDK is `.failed`, and the next `format()` tries `/config` again, as before.
* KontextKit 0.5.0, now up to the next minor version, so its patches arrive without an SDK release. The volume in an ads request comes from KontextKit again, which since 0.4.0 reads it without touching the app's audio session. The in-app browser a click opens is KontextKit's, with its close handler, since 0.5.0.
* An overlay's `duration` and its on-screen time count while its window's scene is active, not the app: on iPad, a second window of the app taking the screen freezes them too.
* Ads never play in Picture in Picture or on an AirPlay screen, where nothing could measure them.
* Privacy manifest: declares the system boot time API (35F9.1, for the on-screen clock and load times), video views (Product Interaction), coarse location and performance data; device facts sent as ad inputs (Other Data Types) are declared apart from error and debug reports (Other Diagnostic Data); device ids, ad data and diagnostics are linked (the install id joins them). Nothing is declared as tracking: no Kontext server uses the data for tracking yet. Publishers' App Store privacy labels should be checked against it.

### Fixed
* An app that pauses its player in `didClick` while an overlay's link opens (the in-app browser appears a moment later) freezes the overlay, as the Kotlin SDK does; before, the pause came with the viewer still in front and ended it `.interrupted`.
* An overlay or pause ad's page reads its own view's size from `show` on, with no safe-area insets; before, a full-screen pause ad's page could lay out for the whole window on its first show.
* A linear ad ended while UIKit was still animating it onto the screen (a `destroy()`, a released `VideoAds`, a creative error right after `show(from:)`) is dismissed once that animation finishes; before, UIKit dropped the dismissal and a black full-screen controller stayed with no way to close it.
* An overlay or pause ad whose own box is wholly off screen where it is placed (a feed scrolled so the player's middle shows, not its top card) ends `.interrupted` at `show`, with no impression.
* A pause ad on screen ends `.interrupted` when another `VideoAds` takes its player (the next page of a feed that shares one player) or the player moves to another item; it no longer holds the app's slot over content it is not for.
* An overlay or pause ad out of sight for a second while its scene is active (a feed cell swiped away, a view moved off screen) ends `.interrupted` and frees the app's slot; `overlayViewDuration` and an overlay's `duration` count only time the ad is seen.
* `isReady` is `false` while the server has switched the SDK off, for every `VideoAds`.
* `load()` throws `creativeFailed(code:)` for a creative that failed, also when the page's error came right after `ad.loaded`; on an ad already shown it returns at once.
* The first `track(_:)` while an overlay is on screen leaves it there; only a player replacing another ends it.
* A page that ends itself after its video completed (`reason: complete`) leaves `isCompleted == true`.
* An ads request lists as `held` only the ads still unshown and valid when it leaves, not when it was started (before `/config` or the ATT dialog).
* The 10 s creative load timeout counts the active time that actually passed.
* `ad.exposure` tells the page `exposedPercentage` in 0–100, as MRAID's `exposureChange` does, not 0–1.
* No viewability verdict (`viewable`, `notViewable`, `viewUndetermined`) for an ad that never had an impression, such as a video overlay nobody started.
* Transparency multiplies along the view's ancestors, for `show` and for viewability: three ancestors at 0.1 leave the ad unseen.
* A click whose `url` is missing or unusable but whose `fallbackUrl` is good opens the fallback, as on Android.
* An end-card click on an ad without end-card click entries (an overlay or pause ad) fires the creative's `click` entries: every accepted click is counted.
* Error reports name an ad's invalidation as both SDKs do (`creativeFailed`, with `code` as its own key).
* An app-install ad whose SKAdNetwork start Apple refused now still sends Apple the matching end.
* A frame page whose connection drops after it started loading fails the ad at once (`didFail`), instead of waiting for the load timeout.
* Example app: leaving the player screen no longer restarts the content when `destroy()` ends an ad on screen.
* `track(_:)` after `destroy()` does nothing; a `track` or `destroy()` in an old player's subscription cancellation wins over the call that cancelled it, instead of crashing the app, and an overlay shown over the old player still ends; a player that played to its end and plays again without a seek still refuses an overlay.

## 0.1.0

Initial release: overlay, pause and linear ads for iOS, on the *Video Ads API & SDK v2* contract. Integration guide: https://docs.kontext.so/video/sdk/swift.
