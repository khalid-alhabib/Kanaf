import SwiftUI

// MARK: - My words

struct MyWordsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let words = Learned.entries
        List {
            if Learned.reviewDue || words.count >= 4 {
                NavigationLink {
                    QuizView(questions: Question.make(from: words))
                } label: {
                    Label(model.lang.isArabic ? "اختبر نفسك" : "Test yourself", systemImage: "checklist")
                        .font(KFont.text(17, model.lang, bold: true))
                        .foregroundStyle(AyahGreen.green)
                }
            }
            ForEach(words) { entry in
                NavigationLink {
                    ScrollView { WordOfDayCard(entry: entry).padding() }
                        .navigationTitle(entry.root).navigationBarTitleDisplayMode(.inline)
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Learned.headword(entry)).font(KFont.custom("ArefRuqaa-Bold", 22, .title3))
                        if let m = entry.meanings.first {
                            Text(m.m).font(KFont.custom("IBMPlexSansArabic-Medium", 14, .subheadline))
                                .foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .arabicBlock()
                }
            }
        }
        .overlay {
            if words.isEmpty {
                ContentUnavailableView(model.lang.isArabic ? "لا كلمات بعد" : "No words yet", systemImage: "character.book.closed",
                                       description: Text(model.lang.isArabic ? "كل كلمة يوم تفتحها تُحفظ هنا." : "Each word of the day you open is kept here."))
            }
        }
        .navigationTitle(model.lang.isArabic ? "الكلمات المتعلَّمة (\(words.count))" : "Learned words (\(words.count))")
    }
}

// MARK: - The quiz: one question at a time, instant feedback

struct QuizView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let questions: [Question]
    @State private var index = 0
    @State private var picked: String?
    @State private var correct = 0

    var body: some View {
        VStack(spacing: 22) {
            ProgressView(value: Double(index), total: Double(max(questions.count, 1)))
                .tint(AyahGreen.green)
                .animation(.spring, value: index)
            if index < questions.count {
                question(questions[index])
            } else {
                finished
            }
        }
        .padding(20)
        .navigationTitle(model.lang.isArabic ? "مراجعة الأسبوع" : "Weekly review")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func question(_ q: Question) -> some View {
        VStack(spacing: 18) {
            Text(model.lang.isArabic ? "أيّ كلمة معناها:" : "Which word means:")
                .font(KFont.text(16, model.lang)).foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            // The clue in a card, its lines flush to one edge: centred lines of uneven length looked ragged.
            Text(q.meaning)
                .font(KFont.custom("IBMPlexSansArabic-SemiBold", 19, .title3))
                .lineSpacing(6)
                .fixedSize(horizontal: false, vertical: true)
                .arabicBlock()
                .padding(16)
                .background(AyahGreen.green.opacity(0.08), in: RoundedRectangle(cornerRadius: 16))
            ForEach(q.choices, id: \.self) { choice in
                Button { pick(choice, q) } label: {
                    Text(choice)
                        .font(KFont.custom("ArefRuqaa-Bold", 24, .title2))
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .foregroundStyle(color(choice, q) == nil ? Color.primary : .white)
                        .background(color(choice, q) ?? Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(.separator), lineWidth: 1))
                }
                .buttonStyle(PressDown())
                .disabled(picked != nil)
                .scaleEffect(picked == choice ? 1.04 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.5), value: picked)
            }
            if picked != nil {
                Button(model.lang.isArabic ? "التالي" : "Next") {
                    withAnimation { picked = nil; index += 1 }
                    if index == questions.count {
                        Learned.reviewed()
                        model.confetti += 1
                    }
                }
                .buttonStyle(.borderedProminent).tint(AyahGreen.green).controlSize(.large)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
            Spacer()
        }
        .id(q.id)
        .transition(.asymmetric(insertion: .move(edge: .leading), removal: .move(edge: .trailing)).combined(with: .opacity))
    }

    private var finished: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: correct == questions.count ? "star.fill" : "checkmark.seal.fill")
                .font(.system(size: 64)).foregroundStyle(correct == questions.count ? .yellow : AyahGreen.green)
                .symbolEffect(.bounce, value: index)
            Text("\(correct) / \(questions.count)").font(KFont.number(56))
            Text(model.lang.isArabic ? "أحسنت! نراك الأسبوع القادم." : "Well done! See you next week.")
                .font(KFont.text(18, model.lang, bold: true))
            Button(model.lang.isArabic ? "تم" : "Done") { dismiss() }
                .buttonStyle(.borderedProminent).tint(AyahGreen.green).controlSize(.large)
            Spacer()
        }
    }

    private func color(_ choice: String, _ q: Question) -> Color? {
        guard let picked else { return nil }
        if choice == q.answer { return AyahGreen.green }
        return choice == picked ? .red : nil
    }

    private func pick(_ choice: String, _ q: Question) {
        withAnimation { picked = choice }
        if choice == q.answer {
            correct += 1
            model.buzz(.success)
        } else {
            model.buzz(.error)
        }
    }
}

// MARK: - Two-week habit review (Today page)

struct ReviewCard: View {
    @Environment(AppModel.self) private var model
    let review: Review

    /// «أجَرتَ فلانًا لمدة أسبوعين»: you've given your جوار shelter this long.
    private var sheltered: String? {
        guard let weeks = review.weeks, weeks >= 2, let home = model.home,
              let other = home.players.first(where: { $0.name != home.me }) else { return nil }
        let name = Strings.player(other.name, model.lang)
        if !model.lang.isArabic { return "You've sheltered \(name) for \(weeks) weeks." }
        let span: String
        switch weeks {
        case 2: span = "أسبوعين"
        case 3...10: span = "\(weeks) أسابيع"
        default: span = "\(weeks) أسبوعًا"
        }
        return "أجَرتَ \(name) لمدة \(span)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.lang.isArabic ? "حصاد الأسبوعين" : "Your two weeks")
                .font(KFont.title(24, model.lang))
            if let line = sheltered {
                Label(line, systemImage: "house.fill")
                    .font(KFont.text(17, model.lang, bold: true))
                    .foregroundStyle(AyahGreen.green)
            }
            Text("\(Dates.format(Dates.parseDay(review.start) ?? Date(), "MMMd", model.lang)) – \(Dates.format(Dates.parseDay(review.end) ?? Date(), "MMMd", model.lang))")
                .font(.subheadline).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 12) {
                ForEach(Array(review.players.enumerated()), id: \.element.id) { i, row in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(Strings.player(row.name, model.lang)).font(KFont.title(22, model.lang))
                            .foregroundStyle(Colorway.of(index: i).text)
                        stat("\(row.days)/14", model.lang.isArabic ? "يومًا نشطًا" : "active days")
                        stat("\(row.longest)", model.lang.isArabic ? "أطول سلسلة" : "longest run")
                        stat("\(row.logs)", model.lang.isArabic ? "تسجيلًا" : "logs")
                        if let top = row.topHabit {
                            Text((model.lang.isArabic ? "الأكثر: " : "Most: ") + Strings.habit(top, model.lang))
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Colorway.of(index: i).tint, in: RoundedRectangle(cornerRadius: 16))
                }
            }
        }
        .padding(18)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }

    private func stat(_ value: String, _ label: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(value).font(KFont.number(28))
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
    }
}
