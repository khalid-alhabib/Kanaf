import SwiftUI

/// Today's word from لسان العرب: a tree, its meanings, an example, maybe its story, and one challenge.
struct WordOfDayCard: View {
    @Environment(AppModel.self) private var model
    let entry: RootEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.lang.isArabic ? "كلمة اليوم" : "Word of the day")
                    .font(KFont.title(22, model.lang)).foregroundStyle(.secondary)
                Spacer()
                Text(entry.familiar ? (model.lang.isArabic ? "مألوفة" : "Familiar")
                                    : (model.lang.isArabic ? "نادرة" : "Rare"))
                    .font(KFont.small(12, bold: true))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.quaternary, in: Capsule())
            }
            if entry.leaves.isEmpty { NoLeavesView(entry: entry) } else { WordTree(entry: entry) }
            if entry.leaves.count > 8 {
                NavigationLink {
                    AllLeavesView(entry: entry)
                } label: {
                    Label(model.lang.isArabic ? "كل الكلمات من الجذر (\(entry.leaves.count))"
                                              : "Every word from this root (\(entry.leaves.count))",
                          systemImage: "list.bullet.indent")
                        .font(KFont.text(16, model.lang, bold: true))
                }
                .tint(AyahGreen.green)
            }
            if let gist = Lisan.shared.gist(day: entry.day) {
                if !entry.leaves.isEmpty { GistView(gist: gist).id("meaning") }    // leafless days show it with the leaf message
            } else { MeaningsList(entry: entry) }
            if let example = entry.example { ExampleView(example: example) }
            if let story = entry.story { StoryView(story: story) }
            NavigationLink {
                FullEntryView(entry: entry)
            } label: {
                Label(model.lang.isArabic ? "المادة كاملة في لسان العرب" : "The full entry in Lisan al-Arab",
                      systemImage: "book")
                    .font(KFont.text(16, model.lang, bold: true))
            }
        }
        .padding(18)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 24))
    }
}

// MARK: - The tree: root letters as the trunk, words as leaves

struct WordTree: View {
    let entry: RootEntry
    @State private var grown = false
    @State private var picked: Leaf?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let leaves = Array(entry.leaves.prefix(8))
        // Simple and compact: the root's letters, a short stem, then its words as leaves that size
        // themselves to the word and wrap into centred rows, so any text size fits.
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                ForEach(Array(entry.letters.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(KFont.custom("ArefRuqaa-Bold", 20, .title3))
                        .foregroundStyle(.white)
                        .frame(minWidth: 34, minHeight: 34)
                        .background(Color.brown.opacity(0.8), in: Circle())
                }
            }
            Text("الجذر (\(entry.type))")
                .font(KFont.custom("IBMPlexSansArabic-Medium", 12, .caption))
                .foregroundStyle(.secondary)
                .padding(.top, 4)
            Capsule().fill(Color.brown.opacity(0.35))
                .frame(width: 2.5, height: grown ? 14 : 0)
                .padding(.vertical, 4)
                .animation(.easeOut(duration: 0.4), value: grown)
            LeafFlow(spacing: 8) {
                ForEach(Array(leaves.enumerated()), id: \.offset) { index, leaf in
                    LeafView(leaf: leaf)
                        .onTapGesture { picked = leaf }
                        .sensoryFeedback(.selection, trigger: picked == leaf) { _, new in new }
                        .popover(isPresented: Binding(get: { picked == leaf }, set: { if !$0 { picked = nil } })) {
                            UsagePopover(leaf: leaf, example: Lisan.shared.example(for: leaf.w, day: entry.day))
                                .presentationCompactAdaptation(.popover)
                        }
                        .scaleEffect(grown ? 1 : 0.6)
                        .opacity(grown ? 1 : 0)
                        .animation(.spring(response: 0.4, dampingFraction: 0.75).delay(0.2 + Double(index) * 0.05), value: grown)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            if reduceMotion { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { grown = true } }
            else { grown = true }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الجذر \(entry.root): " + entry.leaves.map { "\($0.w)، \($0.t)" }.joined(separator: "؛ "))
        .accessibilityHint("المس ورقة لتعرف متى تُستعمل")
    }
}

/// Lays its children out in rows, each row centred, wrapping when the width runs out.
struct LeafFlow: Layout {
    var spacing: CGFloat = 8

    private func rows(_ sizes: [CGSize], width: CGFloat) -> [[Int]] {
        var rows: [[Int]] = [[]], used: CGFloat = 0
        for (i, size) in sizes.enumerated() {
            if !rows[rows.count - 1].isEmpty && used + spacing + size.width > width { rows.append([]); used = 0 }
            used += (rows[rows.count - 1].isEmpty ? 0 : spacing) + size.width
            rows[rows.count - 1].append(i)
        }
        return rows
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 360
        let sizes = subviews.map { $0.sizeThatFits(.init(width: width, height: nil)) }
        let lines = rows(sizes, width: width)
        let height = lines.map { $0.map { sizes[$0].height }.max() ?? 0 }.reduce(0, +) + spacing * CGFloat(max(lines.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.init(width: bounds.width, height: nil)) }
        var y = bounds.minY
        for line in rows(sizes, width: bounds.width) {
            let lineWidth = line.map { sizes[$0].width }.reduce(0, +) + spacing * CGFloat(line.count - 1)
            let lineHeight = line.map { sizes[$0].height }.max() ?? 0
            var x = bounds.midX - lineWidth / 2
            for i in line {
                subviews[i].place(at: CGPoint(x: x, y: y + (lineHeight - sizes[i].height) / 2),
                                  proposal: .init(sizes[i]))
                x += sizes[i].width + spacing
            }
            y += lineHeight + spacing
        }
    }
}

struct LeafView: View {
    let leaf: Leaf

    var body: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 4,
                                           bottomTrailingRadius: 18, topTrailingRadius: 4)
        VStack(spacing: 0) {
            // Regular, not Bold: in Bold the vowel marks crowd into the letters.
            Text(leaf.w)
                .font(KFont.custom("ArefRuqaa-Regular", 21, .title3))
                .foregroundStyle(AyahGreen.green)
                .lineLimit(1)
            Text(leaf.t)      // as written: «فعل مضارع»، «اسم فاعل»، «مصدر»
                .font(KFont.custom("IBMPlexSansArabic-Medium", 11, .caption2))
                .foregroundStyle(AyahGreen.grey)
                .lineLimit(1)
        }
        .padding(.horizontal, 14).padding(.top, 4).padding(.bottom, 6)
        .background(shape.fill(AyahGreen.leaf))
        .overlay(shape.stroke(AyahGreen.green.opacity(0.45), lineWidth: 1))
        .contentShape(shape)
    }

    /// فعل or اسم first, then the detail: «فعل · ماضٍ»، «اسم · فاعل».
    private var mainType: String { leaf.t.hasPrefix("فعل") ? "فعل" : leaf.t.hasPrefix("حرف") ? "حرف" : "اسم" }
    private var detail: String {
        var d = leaf.t
        for prefix in ["فعل ", "اسم "] where d.hasPrefix(prefix) { d.removeFirst(prefix.count) }
        return d
    }
}

/// The trunk, then one curved branch to each leaf.
struct Branches: Shape {
    let base: CGPoint, top: CGPoint, ends: [CGPoint]

    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: base)
        p.addLine(to: top)
        for end in ends {
            p.move(to: top)
            p.addQuadCurve(to: CGPoint(x: end.x, y: end.y - 20), control: CGPoint(x: (top.x + end.x) / 2, y: top.y + 10))
        }
        return p
    }
}

/// A leaf: pointed at both ends, wider in the middle.
struct LeafShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.midY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.midY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.35))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.midY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.35))
        return p
    }
}

/// Every word from the root, grouped by type like a dictionary: all the verbs, all the اسم مفعول, and so on.
struct AllLeavesView: View {
    let entry: RootEntry
    private static let order = ["فعل ماضٍ", "فعل مضارع", "فعل ماضٍ مزيد", "مصدر", "اسم فاعل", "اسم مفعول",
                                "صيغة مبالغة", "صفة مشبهة", "صفة أو اسم تفضيل", "اسم مكان أو زمان", "اسم مكان",
                                "اسم آلة", "اسم مرّة", "اسم هيئة", "جمع", "اسم أو مصدر", "اسم", "اسم أو جمع"]

    var body: some View {
        let groups = Dictionary(grouping: entry.leaves, by: \.t)
        let kinds = groups.keys.sorted { (Self.order.firstIndex(of: $0) ?? 99) < (Self.order.firstIndex(of: $1) ?? 99) }
        List {
            ForEach(kinds, id: \.self) { kind in
                Section {
                    if let note = Usage.note(kind) {
                        Label(note, systemImage: "lightbulb")
                            .font(KFont.custom("IBMPlexSansArabic-Medium", 15, .subheadline))
                            .foregroundStyle(.secondary)
                            .arabicBlock()
                    }
                    ForEach(groups[kind] ?? [], id: \.self) { leaf in
                        Text(leaf.w)
                            .font(KFont.custom("ArefRuqaa-Bold", 22, .title3))
                            .foregroundStyle(AyahGreen.green)
                            .arabicBlock()
                    }
                } header: {
                    Text("\(kind) (\(groups[kind]?.count ?? 0))")
                        .font(KFont.custom("IBMPlexSansArabic-SemiBold", 15, .headline))
                        .arabicBlock()
                }
            }
        }
        .navigationTitle(entry.root)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Meanings, example, story

struct MeaningsList: View {
    @Environment(AppModel.self) private var model
    let entry: RootEntry

    var body: some View {
        if !entry.meanings.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.lang.isArabic ? "معانيها" : "Its meanings")
                    .font(KFont.title(20, model.lang))
                // The same aligned grid as the plain explanation: every word, and every meaning, at one edge.
                Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 10) {
                    ForEach(Array(entry.meanings.prefix(6).enumerated()), id: \.offset) { _, m in
                        GridRow(alignment: .firstTextBaseline) {
                            Text(m.w)
                                .font(KFont.custom("ArefRuqaa-Regular", 21, .title3))
                                .foregroundStyle(AyahGreen.green)
                                .lineLimit(2).minimumScaleFactor(0.7)
                                .frame(maxWidth: 120, alignment: .leading)
                            Text(m.m)
                                .font(KFont.custom("IBMPlexSansArabic-Medium", 15, .body))
                                .lineSpacing(3)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .environment(\.layoutDirection, .rightToLeft)
                Text(model.lang.isArabic ? "من لسان العرب لابن منظور" : "From Lisan al-Arab by Ibn Manzur")
                    .font(KFont.small(12)).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct ExampleView: View {
    @Environment(AppModel.self) private var model
    let example: Example

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.lang.isArabic ? "مثال" : "Example").font(KFont.title(20, model.lang))
            Text(example.kind == "شعر" ? example.text : "يُقال: \(example.text)")
                .font(KFont.custom(example.kind == "شعر" ? "ArefRuqaa-Bold" : "IBMPlexSansArabic-Medium",
                                   example.kind == "شعر" ? 20 : 16))
                .arabicBlock()
            if example.kind == "شعر" {
                Text("— " + (example.by ?? "مجهول")).font(KFont.small(12)).foregroundStyle(.secondary).arabicBlock()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct StoryView: View {
    @Environment(AppModel.self) private var model
    let story: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.lang.isArabic ? "قصتها" : "How it came to be").font(KFont.title(20, model.lang))
            Text("وأصلُ ذلك " + story + ".")
                .font(KFont.custom("IBMPlexSansArabic-Medium", 16, .body))
                .arabicBlock()
            // Any story whose chain is not sahih says so plainly, in the reader's language.
            Label(model.lang.isArabic ? "رواية لغوية يذكرها ابن منظور، ولم يثبت لها سند صحيح"
                                      : "A story Ibn Manzur tells; its chain is not sahih",
                  systemImage: "exclamationmark.triangle")
                .font(KFont.small(12, bold: true))
                .foregroundStyle(.orange)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 14))
    }
}

// MARK: - Full entry and every root

struct FullEntryView: View {
    let entry: RootEntry

    var body: some View {
        ScrollView {
            let text = Lisan.shared.fullText(day: entry.day)
            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(text.components(separatedBy: "|").enumerated())
                            .filter { !$0.element.trimmingCharacters(in: .whitespaces).isEmpty }, id: \.offset) { i, part in
                    // Odd parts are lines of poetry. A line cut by clean_lisan.py is empty and skipped.
                    Text(part.trimmingCharacters(in: .whitespaces))
                        .font(i % 2 == 1 ? KFont.custom("ArefRuqaa-Bold", 20, .body)
                                         : KFont.custom("IBMPlexSansArabic-Medium", 17, .body))
                        .frame(maxWidth: .infinity, alignment: i % 2 == 1 ? .center : .leading)
                        .textSelection(.enabled)
                }
            }
            .padding()
            .environment(\.layoutDirection, .rightToLeft)
        }
        .navigationTitle(entry.root)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct AllRootsView: View {
    @Environment(AppModel.self) private var model
    @State private var typed = ""

    var body: some View {
        let results = Lisan.shared.search(typed)
        List(results, id: \.day) { item in
            NavigationLink {
                if let entry = Lisan.shared.entry(day: item.day) {
                    ScrollView { WordOfDayCard(entry: entry).padding() }
                        .navigationTitle(item.root).navigationBarTitleDisplayMode(.inline)
                }
            } label: {
                Text(item.root).font(KFont.custom("ArefRuqaa-Bold", 22, .title3)).arabicBlock()
            }
        }
        .searchable(text: $typed, prompt: model.lang.isArabic ? "ابحث عن جذر" : "Search a root")
        .navigationTitle(model.lang.isArabic ? "كل الجذور (\(Lisan.shared.count))" : "Every root (\(Lisan.shared.count))")
    }
}


/// Tap a leaf: the word, its form, and when to use that form.
struct UsagePopover: View {
    let leaf: Leaf
    var example: String? = nil      // a sentence from Ibn Manzur's entry that uses the word

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(leaf.w)
                .font(KFont.custom("ArefRuqaa-Bold", 26, .title2))
                .foregroundStyle(AyahGreen.green)
            Text(leaf.t)
                .font(KFont.custom("IBMPlexSansArabic-SemiBold", 14, .caption))
                .foregroundStyle(AyahGreen.grey)
            if let note = Usage.note(leaf.t) {
                Text("متى تستعمله؟ " + note)
                    .font(KFont.custom("IBMPlexSansArabic-Medium", 16, .body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let example {
                Divider()
                Text("مثال").font(KFont.custom("IBMPlexSansArabic-SemiBold", 13, .caption)).foregroundStyle(AyahGreen.grey)
                Text("«\(example)»")
                    .font(KFont.custom("ArefRuqaa-Bold", 18, .body))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 280, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// For a root whose entry has no words to hang as leaves: say so gently, then Ibn Manzur's own explanation.
struct NoLeavesView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let entry: RootEntry
    @State private var fall = false

    var body: some View {
        VStack(spacing: 14) {
            // The root's letters, as on the tree
            HStack(spacing: 6) {
                ForEach(Array(entry.letters.enumerated()), id: \.offset) { _, letter in
                    Text(letter)
                        .font(KFont.custom("ArefRuqaa-Bold", 22, .title2))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.brown.opacity(0.85), in: Circle())
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
            // A single leaf drifts down and settles: there's no tree today.
            Image(systemName: "leaf")
                .font(.system(size: 30))
                .foregroundStyle(AyahGreen.green)
                .rotationEffect(.degrees(fall ? -18 : 24))
                .offset(x: fall ? -10 : 14, y: fall ? 0 : -26)
                .opacity(fall ? 1 : 0)
                .animation(reduceMotion ? nil : .easeInOut(duration: 1.8), value: fall)
            Text(model.lang.isArabic ? "للأسف لا أوراق لهذه الكلمة، لكن إليك شرحها"
                                     : "Unfortunately this word has no leaves, but here is its explanation")
                .font(KFont.text(16, model.lang, bold: true))
                .multilineTextAlignment(.center)
                .opacity(fall ? 1 : 0)
                .animation(.easeOut(duration: 0.8).delay(reduceMotion ? 0 : 1.2), value: fall)
            if let gist = Lisan.shared.gist(day: entry.day) {
                GistView(gist: gist)
                    .opacity(fall ? 1 : 0)
                    .animation(.easeOut(duration: 0.8).delay(reduceMotion ? 0 : 1.4), value: fall)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(model.lang.isArabic ? "شرح ابن منظور" : "Ibn Manzur's explanation")
                    .font(KFont.title(18, model.lang))
                Text(Lisan.shared.fullText(day: entry.day).replacingOccurrences(of: "|", with: "\n"))
                    .font(KFont.custom("IBMPlexSansArabic-Medium", 17, .body))
                    .lineSpacing(6)
                    .arabicBlock()
                    .textSelection(.enabled)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(AyahGreen.leaf.opacity(0.6), in: RoundedRectangle(cornerRadius: 16))
            .opacity(fall ? 1 : 0)
            .animation(.easeOut(duration: 0.8).delay(reduceMotion ? 0 : 1.6), value: fall)
        }
        .frame(maxWidth: .infinity)
        .onAppear { fall = true }
    }
}

/// What the root means, simply: one or two sentences, then its main words with a plain meaning each.
/// In English, each word also shows how to say it.
struct GistView: View {
    @Environment(AppModel.self) private var model
    let gist: Gist

    var body: some View {
        let ar = model.lang.isArabic
        VStack(alignment: .leading, spacing: 10) {
            Text(ar ? "معناها" : "What it means").font(KFont.title(20, model.lang))
            Text(ar ? gist.core_ar : gist.core_en)
                .font(KFont.text(16, model.lang))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            // Each word on one line with its meaning; what its form adds, small, right under the meaning.
            // A grid keeps every word and every meaning starting at the same edge.
            Grid(alignment: .topLeading, horizontalSpacing: 12, verticalSpacing: 10) {
                ForEach(Array(gist.meanings.prefix(6).enumerated()), id: \.offset) { _, m in
                    GridRow(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(m.word)
                                .font(KFont.custom("ArefRuqaa-Regular", 21, .title3))
                                .foregroundStyle(AyahGreen.green)
                                .lineLimit(1).minimumScaleFactor(0.7)
                            if !ar { Text(m.translit).font(KFont.small(12).italic()).foregroundStyle(.secondary) }
                        }
                        .frame(minWidth: 70, alignment: .leading)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(ar ? m.ar : m.en)
                                .font(KFont.text(15, model.lang, bold: true))
                            if let form = ar ? m.form_ar : m.form_en, !form.isEmpty {
                                Text(form).font(KFont.text(13, model.lang)).foregroundStyle(.secondary)
                            }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }

            // Where the scholars differ: each view on its own line, who said it first.
            if let khilaf = gist.khilaf, !khilaf.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(ar ? "خلاف أهل اللغة" : "Where scholars differ")
                        .font(KFont.text(15, model.lang, bold: true))
                    ForEach(Array(khilaf.enumerated()), id: \.offset) { _, view in
                        (Text(view.by + (ar ? ": " : ": ")).bold().foregroundColor(AyahGreen.green)
                         + Text(ar ? view.ar : view.en))
                            .font(KFont.text(14, model.lang))
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(12)
                .background(Palette.empty.opacity(0.6), in: RoundedRectangle(cornerRadius: 14))
            }
            Text(ar ? "بتصرّف من لسان العرب لابن منظور" : "In our own words, from Lisan al-Arab by Ibn Manzur")
                .font(KFont.small(12)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
