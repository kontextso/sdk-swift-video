@testable import KontextVideoSDK
import Testing

/// How a page's close ends an ad, as a table: the reason the page gives, the format and whether the video
/// completed, against the beacon and the end reason.
@Suite
@MainActor
struct CloseOutcomeTests {
    @Test func everyCloseReasonByFormatAndCompletion() {
        // reason, linear, completed, beacon, end reason
        let rows: [(FrameEvent.CloseReason, Bool, Bool, String?, VideoAd.EndReason)] = [
            (.close, true, false, "skip", .skipped),
            (.resume, true, false, "skip", .skipped),
            (.complete, true, false, "skip", .skipped),
            (.close, true, true, "close", .closed),
            (.resume, true, true, "close", .resumed),
            (.complete, true, true, nil, .completed),
            (.close, false, false, "close", .closed),
            (.resume, false, false, "close", .resumed),
            (.complete, false, false, nil, .completed),
            (.close, false, true, "close", .closed),
            (.resume, false, true, "close", .resumed),
            (.complete, false, true, nil, .completed),
        ]
        #expect(rows.count == 12, "every reason × linear × completed")
        for (reason, isLinear, isCompleted, beacon, endReason) in rows {
            let outcome = reason.outcome(isLinear: isLinear, isCompleted: isCompleted, isSkipped: false)
            #expect(outcome.beacon == beacon && outcome.endReason == endReason, "\(reason), linear \(isLinear), completed \(isCompleted)")
        }
    }

    @Test func aLinearAdsEndCardClosedAfterASkipIsAClose() {
        let outcome = FrameEvent.CloseReason.close.outcome(isLinear: true, isCompleted: false, isSkipped: true)
        #expect(outcome.beacon == "close" && outcome.endReason == .closed)
    }
}
