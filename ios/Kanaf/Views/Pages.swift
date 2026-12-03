import SwiftUI

// MARK: - Today: the score, both players, log or nudge

struct TodayView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var showLog = false

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                PageHeader(title: model.lang.isArabic ? "اليوم" : "Today")
                Text(Dates.longToday(model.lang))
                    .font(KFont.text(15, model.lang))
                    .foregroundStyle(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if let nudge = model.nudge {
                    NudgeCard(nudge: nudge) { withAnimation { model.nudge = nil } }
                }
                if let home = model.home {
                    Scoreboard(score: home.score)
                        .clipShape(Capsule())
                        .kanafGlass(in: Capsule())
                    // Side by side on a wide screen (an unfolded phone or iPad), stacked on a phone.
                    let layout = sizeClass == .regular
                        ? AnyLayout(HStackLayout(alignment: .top, spacing: 14))
                        : AnyLayout(VStackLayout(spacing: 14))
                    layout {
                        ForEach(Array(home.players.enumerated()), id: \.element.id) { index, player in
                            PlayerCard(player: player, colorway: .of(index: index), isMe: home.me == player.name,
                                       otherSignedIn: home.me != nil) { showLog = true }
                                .clipShape(RoundedRectangle(cornerRadius: 22))
                        }
                    }
                } else if model.isLoading {
                    ProgressView().padding(.top, 80)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.reload() }
        .sheet(isPresented: $showLog) {
            if let home = model.home { LogSheet(home: home) }
        }
    }
}

// MARK: - Proof: everything you've both logged

struct ProofPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHeader(title: model.t("proof_wall"))
                if let home = model.home {
                    ProofWall(items: home.feed, habits: home.habits, showTitle: false)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.reload() }
    }
}

// MARK: - Words: today's verse, then all of them

struct WordsPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                PageHeader(title: model.lang.isArabic ? "كلمات" : "Words")
                WordOfDayCard(word: Words.ofToday)
                WordsCard(words: Poetry.ofToday)
                ForEach(Poetry.verses.filter { $0 != Poetry.ofToday }, id: \.self) { words in
                    WordsView(words: words)
                        .padding(16)
                        .kanafGlass(in: RoundedRectangle(cornerRadius: 18))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 30)
            .frame(maxWidth: 700)
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Settings: language, reminders, how Kanaf is made, sign out

struct SettingsPage: View {
    @Environment(AppModel.self) private var model
    @State private var confirmSignOut = false

    private var made: [(String, String, String)] {   // symbol, English, Arabic
        [("lock.shield", "\"Stayed clean\" stays private: your friend never sees what from, or your note.",
          "«صمود» يبقى سرًّا: لا يرى صديقك ممّ صمدت ولا ملاحظتك."),
         ("person.badge.key", "No passwords. A passkey with Face ID, kept only on this iPhone.",
          "لا كلمات سر. مفتاح مرور ببصمة الوجه، محفوظ على هذا الجوال فقط."),
         ("network.badge.shield.half.filled", "TLS 1.3 with fresh keys each time. No ads, no trackers.",
          "TLS 1.3 بمفاتيح جديدة في كل مرة. لا إعلانات ولا متتبّعات."),
         ("textformat.123", "We write 1 2 3, not ١ ٢ ٣: 0–9 are the Arabic numerals, the ones that are ours.",
          "نكتب 1 2 3 لا ١ ٢ ٣: فالأرقام 0–9 هي الأرقام العربية، أرقامنا."),
         ("pencil.and.scribble", "Titles in Ruqaa, reading text in Plex, so it's clear on a small screen.",
          "العناوين بخط الرقعة، والنصوص ببلكس لتبقى واضحة على الشاشة الصغيرة.")]
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button(model.t("language")) { model.lang = model.lang.isArabic ? .en : .ar }
                    Button(model.t("reminders_on")) {
                        Task {
                            if await Reminders.requestPermission() { await model.reload() }
                            else if let url = URL(string: UIApplication.openSettingsURLString) {
                                await UIApplication.shared.open(url)
                            }
                        }
                    }
                }
                .font(KFont.text(17, model.lang))
                .foregroundStyle(Palette.ink)

                Section(model.lang.isArabic ? "كيف صُنع كنف" : "How Kanaf is made") {
                    ForEach(made, id: \.0) { item in
                        Label {
                            Text(model.lang.isArabic ? item.2 : item.1).font(KFont.text(15, model.lang))
                        } icon: {
                            Image(systemName: item.0).foregroundStyle(Colorway.of(index: 0).deep)
                        }
                    }
                }

                Section {
                    Button(model.t("sign_out"), role: .destructive) { confirmSignOut = true }
                        .font(KFont.text(17, model.lang))
                }
            }
            .navigationTitle(model.lang.isArabic ? "الإعدادات" : "Settings")
            .confirmationDialog(model.t("sign_out_confirm"), isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button(model.t("sign_out"), role: .destructive) { Task { await model.signOut() } }
                Button(model.t("cancel"), role: .cancel) {}
            }
        }
    }
}
