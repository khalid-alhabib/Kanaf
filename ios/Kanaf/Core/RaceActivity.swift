import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Today's «ضد» race with one جار, as a Live Activity: in the Dynamic Island and on the Lock Screen.
/// Shared by the app (which starts and updates it) and the widget extension (which draws it).
/// The server updates it with Apple push notifications too, so it changes even while Kanaf is closed.
/// It never holds a habit's name or a note: only names you both see, scores and a short line.
/// The JSON keys of ContentState are what the server sends (app.py, live_state): keep them in step.
struct RaceAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var myScore: Int
        var theirScore: Int
        var streak: Int
        var myDone: Bool
        var theirDone: Bool
        /// A short line for something that just happened ("بدر سجّل ✨"), or nil when it's quiet.
        var flash: String?
        /// Bumped on every new event, so the island shines again even when the line is the same.
        var flashID: Int
        /// When the flash happened, in Unix seconds (plain numbers travel safely in push JSON):
        /// it shines bright for a while, then calms down.
        var flashAt: Double?
    }

    var groupID: String
    var myName: String
    var theirName: String
    var arabic: Bool
}

extension RaceAttributes.ContentState {
    /// Still shining: within 10 minutes of the last event.
    func shining(at now: Date = .now) -> Bool {
        guard flash != nil, let at = flashAt else { return false }
        return now.timeIntervalSince1970 - at < 600
    }
}
