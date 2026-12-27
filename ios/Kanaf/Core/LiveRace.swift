import ActivityKit
import Foundation

/// Keeps the «ضد» race Live Activity (Dynamic Island, Lock Screen) in step with the app, and tells the
/// server the push tokens it needs to update it, or start it, while Kanaf is closed.
/// Built on Apple's ActivityKit. Nothing about habits or notes goes in it: names, scores, a short line.
@MainActor
enum LiveRace {
    private static var watching = Set<String>()        // activities whose push tokens are being followed
    private static var started = false

    /// Development builds (installed from Xcode) get Apple's sandbox push server; App Store builds production.
    static var sandbox: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    /// Start following push tokens once: the push-to-start token (iOS 17.2+) and every activity's update token.
    static func begin(_ api: @escaping () -> API) {
        guard !started else { return }
        started = true
        if #available(iOS 17.2, *) {
            Task {
                for await data in Activity<RaceAttributes>.pushToStartTokenUpdates {
                    try? await api().liveToken(kind: "start", token: hex(data), group: nil, sandbox: sandbox)
                }
            }
        }
        for activity in Activity<RaceAttributes>.activities { watch(activity, api) }
        Task {   // activities the server started by push: follow their update tokens too
            for await activity in Activity<RaceAttributes>.activityUpdates { watch(activity, api) }
        }
    }

    private static func watch(_ activity: Activity<RaceAttributes>, _ api: @escaping () -> API) {
        guard !watching.contains(activity.id) else { return }
        watching.insert(activity.id)
        let group = activity.attributes.groupID
        Task {
            for await data in activity.pushTokenUpdates {
                try? await api().liveToken(kind: "update", token: hex(data), group: group, sandbox: sandbox)
            }
        }
    }

    /// The race as the home screen shows it now, for this group. A flash makes the island shine.
    static func sync(_ home: HomeState, lang: Lang, flash: String? = nil, api: @escaping () -> API) async {
        guard ActivityAuthorizationInfo().areActivitiesEnabled,
              let group = home.group, let meName = home.me,
              let mine = home.players.firstIndex(where: { $0.name == meName }),
              let theirs = home.players.indices.first(where: { $0 != mine }) else { return }
        let wins = Scoreboard.wins(home)
        let existing = Activity<RaceAttributes>.activities.first { $0.attributes.groupID == group && $0.activityState == .active }
        let old = existing?.content.state
        var state = RaceAttributes.ContentState(
            myScore: wins[safe: mine] ?? 0, theirScore: wins[safe: theirs] ?? 0,
            streak: home.players[mine].streak,
            myDone: home.players[mine].doneToday, theirDone: home.players[theirs].doneToday,
            flash: old?.flash, flashID: old?.flashID ?? 0, flashAt: old?.flashAt)
        if let flash {
            state.flash = flash
            state.flashID += 1
            state.flashAt = Date().timeIntervalSince1970
        }
        // Stale after 8 hours (the most a Live Activity stays live); the server starts a fresh one by push.
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(8 * 3600),
                                      relevanceScore: state.shining() ? 100 : 50)
        if let existing {
            guard flash != nil || old != state else { return }
            if let flash {
                // An alert makes the island expand on its own and the Lock Screen light up.
                await existing.update(content, alertConfiguration: AlertConfiguration(
                    title: LocalizedStringResource(stringLiteral: flash), body: "", sound: .default))
            } else {
                await existing.update(content)
            }
        } else {
            let attributes = RaceAttributes(groupID: group, myName: Strings.player(meName, lang),
                                            theirName: Strings.player(home.players[theirs].name, lang),
                                            arabic: lang.isArabic)
            if let activity = try? Activity.request(attributes: attributes, content: content, pushType: .token) {
                watch(activity, api)
            }
        }
    }

    /// Signing out: no race on the Lock Screen or in the island any more.
    static func endAll() async {
        for activity in Activity<RaceAttributes>.activities {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func hex(_ data: Data) -> String { data.map { String(format: "%02x", $0) }.joined() }
}
