import AuthenticationServices
import Observation
import SwiftUI
import UIKit

@MainActor
@Observable
final class AppModel {
    var token: String?
    var home: HomeState?
    var stats: Stats?
    var nudge: Nudge?             // shown once as a card, then marked seen
    var isLoading = false
    var isSigningIn = false
    var message: String?          // a short toast after an action
    var celebration: (verse: Saying, hadith: Saying)?
    var rootMoment: RootMoment?   // a few roots get their own moment when tapped (Sayings.moment)
    /// Kept here, not in a view: switching language rebuilds every view, and a view's own state would
    /// start over (showing the tour again, and jumping back to Today).
    var showTour: Bool = {
        #if DEBUG
        let env = ProcessInfo.processInfo.environment
        if env["KANAF_NOTOUR"] != nil { return false }
        if env["KANAF_TOUR"] != nil { return true }
        #endif
        return !Intro.toured
    }()
    var tab: Int = {
        #if DEBUG
        return Int(ProcessInfo.processInfo.environment["KANAF_TAB"] ?? "") ?? 0
        #else
        return 0
        #endif
    }()
    var leavingHabit: String?
    /// The «دوّن» sheet, open from Today or straight from the widget (kanaf://log).
    var showLog = ProcessInfo.processInfo.environment["KANAF_LOG"] != nil   // testing: open «دوّن» at launch
    /// Kanaf's mission: once, the first time you sign in.
    var showMission: Bool = {
        #if DEBUG
        if ProcessInfo.processInfo.environment["KANAF_MISSION"] != nil { return true }
        if ProcessInfo.processInfo.environment["KANAF_NOTOUR"] != nil { return false }
        #endif
        return !MissionView.seen
    }()

    func open(_ url: URL) {
        guard url.scheme == "kanaf", isSignedIn else { return }
        tab = 0                                      // kanaf://today (the Dynamic Island) or kanaf://log
        if url.host == "log" { showLog = true }
    }

    // MARK: Haptics
    //
    // Haptics only, no sounds. Apple's own (SwiftUI sensoryFeedback, played once by the root view) and
    // Kanaf's success pattern. They follow the iPhone's "System Haptics" setting. Used where Apple uses them: a choice made, something done, something wrong.
    struct Haptic: Equatable { let kind: SensoryFeedback; let id = UUID() }
    var haptic: Haptic?
    /// A haptic. Success is Kanaf's own rising pattern (Core Haptics); the rest are Apple's standard ones.
    func buzz(_ kind: SensoryFeedback) {
        messageKind = kind
        if kind == .success && SuccessHaptic.supported { SuccessHaptic.play() } else { haptic = Haptic(kind: kind) }
    }

    /// The big one, for logging and adding a habit: an explosion you can feel.
    func celebrate() {
        messageKind = .success
        if SuccessHaptic.supported { SuccessHaptic.explode() } else { haptic = Haptic(kind: .success) }
    }

    /// How the next message banner looks: green, amber, red or plain. Set by the haptic that comes with it.
    var messageKind: SensoryFeedback?
    /// «لمسات» hide on one page, picked at random each time the app opens (Today, Proof, Words or Numbers).
    let touchesPage: Int = {
        #if DEBUG
        if let pinned = Int(ProcessInfo.processInfo.environment["KANAF_TOUCHES"] ?? "") { return pinned }
        #endif
        return Int.random(in: 0...3)
    }()     // shows the "leaving a habit" moment after you add one to quit
    var confetti = 0              // bump to fire a burst   // after logging Quran or hadith memorisation
    var signInError: String?
    var photos: [Int: UIImage] = [:]

    /// المظهر: follow the iPhone (nil), or always فاتح or داكن. Saved on this phone.
    enum Theme: String, CaseIterable { case auto, light, dark
        var scheme: ColorScheme? { self == .light ? .light : self == .dark ? .dark : nil }
    }
    var theme: Theme = Theme(rawValue: UserDefaults.standard.string(forKey: "theme") ?? "") ?? .auto {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: "theme"); buzz(.selection) }
    }

    /// The newest log seen from a جار, per group, so their new logs give a buzz when they arrive.
    private var seenLog: [String: Int] = [:]

    var lang: Lang {
        didSet {
            UserDefaults.standard.set(lang.rawValue, forKey: "lang")
            Task { await reload() }   // reschedules notifications, and tells the server, in the new language
        }
    }

    var isSignedIn: Bool { token != nil }
    var api: API { API(token: token, group: group) }
    /// The جار of the group of two you're looking at. Kept between launches.
    private(set) var group: String? = UserDefaults.standard.string(forKey: "group")

    /// Change the group you're looking at, and keep it for next time.
    private func setGroup(_ id: String?) {
        group = id
        UserDefaults.standard.set(id, forKey: "group")
    }

    init() {
        lang = Lang(rawValue: UserDefaults.standard.string(forKey: "lang") ?? "") ?? .ar   // Kanaf is for Saudis: Arabic first
        #if DEBUG
        // Testing only: KANAF_DEBUG_TOKEN skips sign-in in the Simulator. Never in release builds.
        leavingHabit = ProcessInfo.processInfo.environment["KANAF_LEAVING"]   // preview the quit moment
        if let name = ProcessInfo.processInfo.environment["KANAF_LIGHT"] { celebration = Sayings.memorisation(name) }
        if let debugToken = ProcessInfo.processInfo.environment["KANAF_DEBUG_TOKEN"] { token = debugToken; showSaved(); return }
        #endif
        token = Keychain.load()
        showSaved()
    }

    /// Open at once with what the phone last saw; reload() replaces it a moment later.
    private func showSaved() {
        guard token != nil else { return }
        home = API.savedState()
        stats = API.savedStats()
        if let names = home?.names { Strings.displayNames.merge(names) { _, new in new } }
    }

    func t(_ key: String, _ args: CVarArg...) -> String {
        Strings.t(key, lang, args: args)
    }

    // MARK: Sign in / out

    /// Sign in with a code from your other device. Nothing opens: no browser, no sheet.
    func signIn(code: String) async {
        signInError = nil
        if code.filter({ $0.isLetter || $0.isNumber }).count < 10 {
            signInError = t("link_empty"); buzz(.error); return
        }
        isSigningIn = true
        defer { isSigningIn = false }
        do {
            let result = try await API(token: nil).redeemLink(code)
            Keychain.save(result.token)
            token = result.token
            await reload()
        } catch APIError.network {
            signInError = t("network"); buzz(.error)
        } catch {
            signInError = t("link_bad"); buzz(.error)
        }
    }

    func makeLinkCode() async -> String? {
        do { return try await api.newLink() } catch { handle(error); return nil }
    }

    func signIn(using session: WebAuthenticationSession) async {
        isSigningIn = true
        signInError = nil
        defer { isSigningIn = false }
        let request = SignIn.makeRequest()
        do {
            let callback = try await session.authenticate(using: request.url,
                                                          callbackURLScheme: Config.callbackScheme,
                                                          preferredBrowserSession: .shared)
            guard let code = SignIn.code(from: callback, expecting: request.state) else {
                signInError = t("signin_failed"); buzz(.error); return
            }
            let result = try await API(token: nil).exchange(code: code, verifier: request.verifier)
            Keychain.save(result.token)
            token = result.token
            await reload()
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            // You closed the sheet: nothing to report.
        } catch APIError.network {
            signInError = t("network"); buzz(.error)
        } catch {
            signInError = t("signin_failed"); buzz(.error)
        }
    }

    func signOut() async {
        await api.removeDevice(E2E.deviceID)
        await api.signOut()
        E2E.forget()                 // this phone's photo keys and opened photos go too
        setGroup(nil)
        Keychain.delete()
        token = nil
        home = nil
        stats = nil; allStats = nil; numbersAll = false
        Snapshot.clear(); forgetGroups()
        photos = [:]
        await Reminders.reschedule(loggedToday: true, streak: 0, lang: lang, cancelAll: true)
    }

    // MARK: Data

    func reload() async {
        guard isSignedIn else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let state = try await api.state()
            // Keep every جار's name, not only this group's: switching never shows «ضيف» for a moment.
            Strings.displayNames.merge(state.names) { _, new in new }
            for g in state.groups { Strings.displayNames[g.id] = g.name }
            home = state
            if group != state.group { setGroup(state.group) }
            groups = state.groups
            if let g = state.group {
                savedHomes[g] = state
                // Your جار logged since you last looked: a success buzz (and chime), like seeing it happen.
                let theirs = state.feed.filter { $0.player != state.me }.map(\.id).max() ?? 0
                if let seen = seenLog[g], theirs > seen {
                    buzz(.success)
                    if let who = state.feed.first(where: { $0.id == theirs }) { message = t("friend_logged", Strings.player(who.player, lang)) }
                }
                seenLog[g] = theirs
            }
            Task { await fetchOtherGroups() }
            if !keysChecked { keysChecked = true; await E2E.register(api) }
            groupKeys = (try? await api.groupKeys()) ?? groupKeys
            openNotes(state.feed)
            if let latest = state.nudges.first {
                nudge = latest
                await api.markNudgesSeen()
            }
            if let me = state.players.first(where: { $0.name == state.me }) {
                // A freeze saved the streak: say so once, the first time the app opens after.
                let today = Date().formatted(.iso8601.year().month().day())
                if me.justFrozen == true, UserDefaults.standard.string(forKey: "frozenShown") != today {
                    UserDefaults.standard.set(today, forKey: "frozenShown")
                    message = t("freeze_used", me.streak, me.freezes ?? 0)
                    buzz(.warning)
                }
                await Reminders.reschedule(loggedToday: me.doneToday, streak: me.streak, lang: lang, freezes: me.freezes ?? 0)
                WidgetShare.save(streak: me.streak, doneToday: me.doneToday)
            }
        } catch {
            handle(error)
        }
    }

    /// toAll: one log for each of your جيران (each sealed only for that group's phones). Otherwise just this group.
    func log(habit: Habit, note: String, photo: UIImage?, toAll: Bool = false) async -> Bool {
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty && !habit.isPrivate { message = t("note_required"); buzz(.warning); return false }
        // A private log never sends a photo.
        let jpeg = habit.isPrivate ? nil : photo.flatMap { Self.shrink($0) }
        do {
            // Every note and photo is sealed here, on this phone, before it goes anywhere.
            await E2E.register(api)
            guard let me = home?.me else { return false }
            // Each log belongs to one group: what you do with one جار stays between the two of you.
            let targets: [String?] = toAll && groups.count > 1 ? groups.map { Optional($0.id) } : [group]
            for partner in targets {
                let groupAPI = API(token: token, group: partner)
                var bundles = try await groupAPI.keyBundles()
                // Checked safety number changed (a new phone, or someone in between)? Don't send until checked again.
                if let partner, let checked = E2E.verified(partner),
                   checked != E2E.safetyNumber(bundles, me: me, them: partner) {
                    message = t("safety_changed", Strings.player(partner, lang)); buzz(.warning)
                    return false
                }
                if habit.isPrivate { bundles = bundles.filter { $0.owner == me } }   // a private note: only your own phones
                guard bundles.contains(where: { $0.id == E2E.deviceID }) else { message = t("keys_not_ready"); return false }
                let sealed = try E2E.seal(note: trimmed, habit: habit.name, photo: jpeg, for: bundles)
                try await groupAPI.log(habit: habit.name, sealed: sealed)
            }
            if targets.count > 1 { await refreshAll() } else { await reload() }
            if let me = home?.me, let mine = home?.players.first(where: { $0.name == me }) {
                // Leaving a habit is the harder road: say so, so it feels like the win it is.
                message = t(habit.isPrivate ? "logged_leaving" : "logged", Strings.player(me, lang), mine.streak)
            }
            celebrate()
            confetti += 1
            if let words = Sayings.memorisation(habit.name) { celebration = words }
            return true
        } catch {
            handle(error)
            return false
        }
    }

    /// Add or remove a habit category. Both of you share the list; removing keeps old logs.
    /// Adding a habit, fast: the save starts the moment you tap Add (while the sheet is still closing)…
    private var savingHabit: Task<Bool, Never>?

    func startAddingHabit(_ new: NewHabit) {
        let api = api
        savingHabit = Task {
            do { try await api.changeHabit("add", name: new.name, emoji: new.emoji, isPrivate: new.isPrivate); return true }
            catch APIError.server(let key) { message = t(key); buzz(.warning); return false }
            catch { handle(error); return false }
        }
    }

    /// …and once it has closed, the habit shows and the celebration plays straight away. The pages catch up
    /// from the server behind it; if the save failed, the habit is taken back out (and the error shown).
    func finishAddingHabit(_ new: NewHabit) {
        let habit = Habit(name: new.name, emoji: new.emoji, isPrivate: new.isPrivate)
        if home?.habits.contains(where: { $0.name == habit.name }) == false { home?.habits.append(habit) }
        if new.isPrivate { leavingHabit = new.name } else {
            celebrate()
            if let words = Sayings.memorisation(new.name) { celebration = words }
        }
        let saving = savingHabit
        Task {
            if await saving?.value == true {
                await refreshAll()          // every page: Today, Proof, Numbers, and your other groups
            } else {
                home?.habits.removeAll { $0.name == habit.name }
            }
        }
    }

    func changeHabit(_ action: String, name: String, emoji: String = "", isPrivate: Bool = false) async {
        do {
            try await api.changeHabit(action, name: name, emoji: emoji, isPrivate: isPrivate)
            await refreshAll()          // every page: Today, Proof, Numbers, and your other groups
            // A habit to quit gets its own moment (and its own buzz) below: no explosion first.
            if action == "add" && !isPrivate { celebrate() } else if action != "add" { buzz(.impact(weight: .light)) }
            if action == "add" && isPrivate { leavingHabit = name }
            if action == "add" && !isPrivate, let words = Sayings.memorisation(name) { celebration = words }
        } catch APIError.server(let key) {
            message = t(key); buzz(.warning)
        } catch {
            handle(error)
        }
    }

    func delete(_ item: FeedItem) async {
        do {
            try await api.delete(id: item.id)
            photos[item.id] = nil
            OpenedPhotos.remove(item.id)
            E2E.forgetLog(item.id); notes[item.id] = nil
            message = t("deleted"); buzz(.impact(weight: .medium))
            await refreshAll()
        } catch {
            handle(error)
        }
    }

    /// A photo: opened here before (kept on this phone), or opened now from its sealed copy.
    func photo(for item: FeedItem) async -> UIImage? {
        let id = item.id
        if let cached = photos[id] { return cached }
        var image: UIImage?
        if item.sealed == true {
            if let kept = OpenedPhotos.load(id) {
                image = UIImage(data: kept)
            } else if let key = logKey(item), let sealed = try? await api.sealedPhoto(id: id),
                      let opened = try? E2E.openPhoto(sealed, key: key.key) {
                OpenedPhotos.save(opened, id: id)
                image = UIImage(data: opened)
            }
        }
        photos[id] = image
        return image
    }

    private var keysChecked = false

    /// Notes opened on this phone, by log.
    var notes: [Int: String] = [:]

    /// A log's key, if this phone may open it: kept from before, or unwrapped now, only when the sender
    /// is one of this group's phones and the safety number hasn't changed.
    func logKey(_ item: FeedItem) -> E2E.SymmetricKeyBox? {
        if let kept = try? E2E.logKey(item.id, envelope: nil, senderSigning: nil) { return .init(kept) }
        guard safety != .changed, let signer = item.senderSigning,
              groupKeys.contains(where: { $0.signing == signer }) else { return nil }
        return (try? E2E.logKey(item.id, envelope: item.envelope, senderSigning: signer)).map { .init($0) }
    }

    /// Open every sealed note in the feed that this phone can.
    private func openNotes(_ feed: [FeedItem]) {
        for item in feed where notes[item.id] == nil {
            guard let sealed = item.sealedNote.flatMap({ Data(base64Encoded: $0) }), let key = logKey(item),
                  let text = try? E2E.openNote(sealed, key: key.key, habit: item.habit) else { continue }
            notes[item.id] = text
        }
    }

    /// The note to show: opened here, or an old one from before encryption.
    func noteText(_ item: FeedItem) -> String? { notes[item.id] ?? item.note }

    // MARK: Safety numbers

    /// Every phone key in the group you're looking at.
    var groupKeys: [E2E.Bundle] = []

    enum Safety { case verified, unverified, changed, noKeys }

    var safetyNumber: String? {
        guard let me = home?.me, let partner = group,
              groupKeys.contains(where: { $0.owner == partner }), groupKeys.contains(where: { $0.owner == me }) else { return nil }
        return E2E.safetyNumber(groupKeys, me: me, them: partner)
    }

    var safety: Safety {
        guard let partner = group, let number = safetyNumber else { return .noKeys }
        guard let checked = E2E.verified(partner) else { return .unverified }
        return checked == number ? .verified : .changed
    }

    /// «تصفير العداد»: the «ضد» score with this جار goes back to 0 – 0 (your جار is told). The streak stays.
    func resetRace() async {
        do {
            try await api.resetRace()
            await reload()
            message = lang.isArabic ? "صفر لصفر: السباق من جديد" : "0 – 0: the race starts again"
            buzz(.success)
        } catch {
            message = t(error.localizedDescription); buzz(.error)
        }
    }

    func markVerified() {
        guard let partner = group, let number = safetyNumber else { return }
        E2E.markVerified(partner, number: number)
        message = t("safety_match"); buzz(.success)
        safetyTick += 1
    }

    var safetyTick = 0     // so views redraw after verifying
    var checkingSafety: HomeState.Group?   // the safety number sheet, shown from Settings

    // MARK: Groups of two

    /// Your جيران, kept apart from `home` so the bar stays put while a group loads.
    var groups: [HomeState.Group] = []

    private func forgetGroups() { groups = []; savedHomes = [:]; savedStats = [:]; savedKeys = [:] }

    /// Fetch the other groups' screens ahead, so switching to one is instant.
    private func fetchOtherGroups() async {
        for friend in groups where friend.id != group && savedHomes[friend.id] == nil {
            if let state = try? await API(token: token, group: friend.id).state(save: false) { savedHomes[friend.id] = state }
        }
    }

    /// Each group's last screen, so switching جار shows it at once, then refreshes behind.
    private var savedHomes: [String: HomeState] = [:]
    private var savedStats: [String: Stats] = [:]
    private var savedKeys: [String: [E2E.Bundle]] = [:]

    func switchGroup(to partner: String) async {
        guard partner != group else { return }
        buzz(.selection)
        if let g = group { savedHomes[g] = home; savedStats[g] = stats; savedKeys[g] = groupKeys }
        setGroup(partner)
        if let name = groups.first(where: { $0.id == partner })?.name { Strings.displayNames[partner] = name }
        home = savedHomes[partner]      // never another group's screen, even for a moment
        stats = savedStats[partner]
        groupKeys = savedKeys[partner] ?? []
        await reload()
        await loadStats()
    }

    func invite() async -> (code: String, link: String)? {
        do { let made = try await api.invite(); buzz(.success); return made }
        catch APIError.server(let key) { message = t(key); buzz(.warning) } catch { handle(error) }
        return nil
    }

    func acceptInvite(_ code: String) async -> Bool {
        do {
            try await api.acceptInvite(code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased())
            message = t("invite_joined"); buzz(.success)
            setGroup(nil)
            await reload()
            if let newest = home?.groups.last?.id { await switchGroup(to: newest) }
            return true
        } catch APIError.server(let key) { message = t(key); buzz(.warning) } catch { handle(error) }
        return false
    }

    func leave(_ partner: String) async {
        do {
            try await api.leave(partner)
            E2E.unverify(partner)
            if group == partner { setGroup(nil) }
            message = t("partner_left"); buzz(.impact(weight: .medium))
            await reload()
        } catch { handle(error) }
    }

    /// Everything goes, for good, then this phone signs out.
    func deleteAccount() async {
        do {
            try await api.deleteAccount()
            E2E.forget()
            setGroup(nil)
            Keychain.delete(); token = nil; home = nil; stats = nil; allStats = nil; numbersAll = false
            Snapshot.clear(); forgetGroups(); photos = [:]
            await Reminders.reschedule(loggedToday: true, streak: 0, lang: lang, cancelAll: true)
        } catch { handle(error) }
    }

    /// Pull down on any page: names, logs, notes, photos and charts all come fresh.
    func refreshAll() async {
        photos = [:]
        // Other groups' saved pages are out of date too (your habits show in every group): fetch them again.
        if let g = group { savedHomes = savedHomes.filter { $0.key == g } } else { savedHomes = [:] }
        savedStats = [:]
        await reload()
        await loadStats()
        if numbersAll { await loadAllStats() }
    }

    /// Numbers: you against all your جيران, instead of the group you're looking at.
    var numbersAll = false
    var allStats: Stats?

    func loadAllStats() async {
        do { allStats = try await api.allStats() } catch { handle(error) }
    }

    func loadStats() async {
        do { stats = try await api.stats() } catch { handle(error) }
    }

    func renameGuest(_ name: String, partner: String? = nil) async {
        do {
            message = try await api.renameGuest(name, with: partner ?? group)
            buzz(.success)
            await refreshAll()          // the new name shows on every page at once
        } catch APIError.server(let key) { message = t(key); buzz(.warning) } catch { handle(error) }
    }

    func sendNudge(words: String? = nil, hadith: Bool = false) async {
        do {
            try await api.nudge(message: words, kind: hadith ? "hadith" : "poetry")
            let other = home?.players.first(where: { $0.name != home?.me })?.name ?? ""
            message = t("nudged", Strings.player(other, lang))
            buzz(.impact(weight: .medium))
        } catch APIError.server(let key) where key == "wait" {
            message = t("nudge_wait"); buzz(.warning)
        } catch {
            handle(error)
        }
    }

    private func handle(_ error: Error) {
        if error is CancellationError { return }      // a request the app itself stopped (e.g. a refresh redrawn): say nothing
        if case APIError.signedOut = error {} else { buzz(.error) }
        switch error {
        case APIError.signedOut:
            Keychain.delete(); token = nil; home = nil
        case APIError.network:
            message = t("network")
        case APIError.server(let key) where key == "note_required":
            message = t("note_required")
        default:
            message = t("error")
        }
    }

    /// Phone photos are 3-8 MB. Resize to 1280 px as JPEG (~200 KB), like the website does.
    static func shrink(_ image: UIImage) -> Data? {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1280 / max(longest, 1))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return resized.jpegData(compressionQuality: 0.8)
    }
}
