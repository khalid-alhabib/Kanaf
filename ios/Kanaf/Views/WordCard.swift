import SwiftUI

/// Today's word from لسان العرب: a tree, its meanings, an example, maybe its story, and one challenge.
struct WordOfDayCard: View {
    @Environment(AppModel.self) private var model
    let entry: RootEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .firstTextBaseline) {
                Text(model.lang.isArabic ? "كلمة اليوم" : "Word of the day")
                    .font(KFont.title(22, model.lang)).foregroundStyle(.secondary)
                Spacer()
                Text(entry.familiar ? (model.lang.isArabic ? "مألوفة" : "Familiar")
                                    : (model.lang.isArabic ? "نادرة" : "Rare"))
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(.quaternary, in: Capsule())
            }
            WordTree(entry: entry)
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
            MeaningsList(entry: entry)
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
        GeometryReader { geo in
            let spots = positions(count: leaves.count, in: geo.size)
            let perRow = CGFloat(leaves.count > 4 ? Int(ceil(Double(leaves.count) / 2)) : max(leaves.count, 1))
            let leafSize = CGSize(width: min(112, geo.size.width / perRow - 6), height: 66)
            let junction = CGPoint(x: geo.size.width / 2, y: 112)   // the root sits on top; branches hang down
            ZStack {
                // Trunk and branches draw themselves in.
                Branches(base: CGPoint(x: geo.size.width / 2, y: 58), top: junction, ends: spots)
                    .trim(from: 0, to: grown ? 1 : 0)
                    .stroke(Color.brown.opacity(0.55), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                    .animation(.easeOut(duration: 0.9), value: grown)
                // Leaves: the word, and its type underneath
                ForEach(Array(leaves.enumerated()), id: \.offset) { index, leaf in
                    LeafView(leaf: leaf)
                        .frame(width: leafSize.width, height: leafSize.height)
                        .onTapGesture { picked = leaf }
                        .popover(isPresented: Binding(get: { picked == leaf }, set: { if !$0 { picked = nil } })) {
                            UsagePopover(leaf: leaf, example: Lisan.shared.example(for: leaf.w, day: entry.day))
                                .presentationCompactAdaptation(.popover)
                        }
                        .scaleEffect(grown ? 1 : 0.1, anchor: .top)
                        .opacity(grown ? 1 : 0)
                        .animation(.spring(response: 0.45, dampingFraction: 0.6).delay(0.5 + Double(index) * 0.07), value: grown)
                        .position(spots[index])
                }
                // The root, at the top
                VStack(spacing: 4) {
                    HStack(spacing: 6) {
                        ForEach(Array(entry.letters.enumerated()), id: \.offset) { _, letter in
                            Text(letter)
                                .font(.custom("ArefRuqaa-Bold", size: 22, relativeTo: .title2))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(Color.brown.opacity(0.85), in: Circle())
                        }
                    }
                    Text("الجذر (\(entry.type))")
                        .font(.custom("IBMPlexSansArabic-SemiBold", size: 13, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                }
                .position(x: geo.size.width / 2, y: 30)
            }
        }
        .frame(height: leaves.count > 4 ? 380 : 290)
        .onAppear {
            if reduceMotion { var t = Transaction(); t.disablesAnimations = true; withTransaction(t) { grown = true } }
            else { grown = true }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الجذر \(entry.root): " + entry.leaves.map { "\($0.w)، \($0.t)" }.joined(separator: "؛ "))
        .accessibilityHint("المس ورقة لتعرف متى تُستعمل")
    }

    /// Leaves hanging under the root: up to 4 in the first row, the rest below; the outer ones sit a little higher.
    private func positions(count: Int, in size: CGSize) -> [CGPoint] {
        let rows: [Int] = count > 4 ? [Int(ceil(Double(count) / 2)), count / 2] : [count]
        var spots: [CGPoint] = []
        for (r, n) in rows.enumerated() {
            let y = size.height - 44 - CGFloat(rows.count - 1 - r) * 90
            for i in 0..<n {
                let step = size.width / CGFloat(n)
                let x = step * (CGFloat(i) + 0.5)
                let lift = abs(x - size.width / 2) / size.width * 30
                spots.append(CGPoint(x: x, y: y - lift))
            }
        }
        return spots
    }
}

struct LeafView: View {
    let leaf: Leaf

    var body: some View {
        VStack(spacing: 1) {
            Text(leaf.w)
                .font(.custom("ArefRuqaa-Bold", size: 21, relativeTo: .title3))
                .foregroundStyle(AyahGreen.green)
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(leaf.t)      // as written: «فعل مضارع»، «اسم فاعل»، «مصدر»
                .font(.custom("IBMPlexSansArabic-Medium", size: 11, relativeTo: .caption2))
                .foregroundStyle(AyahGreen.grey)
                .lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LeafShape().fill(AyahGreen.leaf))
        .overlay(LeafShape().stroke(AyahGreen.green.opacity(0.6), lineWidth: 1.2))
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
                            .font(.custom("IBMPlexSansArabic-Medium", size: 15, relativeTo: .subheadline))
                            .foregroundStyle(.secondary)
                            .arabicBlock()
                    }
                    ForEach(groups[kind] ?? [], id: \.self) { leaf in
                        Text(leaf.w)
                            .font(.custom("ArefRuqaa-Bold", size: 22, relativeTo: .title3))
                            .foregroundStyle(AyahGreen.green)
                            .arabicBlock()
                    }
                } header: {
                    Text("\(kind) (\(groups[kind]?.count ?? 0))")
                        .font(.custom("IBMPlexSansArabic-SemiBold", size: 15, relativeTo: .headline))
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
                ForEach(Array(entry.meanings.prefix(6).enumerated()), id: \.offset) { i, m in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text("\(i + 1)").font(.caption.bold()).foregroundStyle(.secondary).monospacedDigit()
                        (Text(m.w).font(.custom("ArefRuqaa-Bold", size: 19, relativeTo: .body)).foregroundColor(AyahGreen.green)
                         + Text(": ") + Text(m.m))
                            .font(.custom("IBMPlexSansArabic-Medium", size: 16, relativeTo: .body))
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                    }
                    .environment(\.layoutDirection, .rightToLeft)
                }
                Text(model.lang.isArabic ? "من لسان العرب لابن منظور" : "From Lisan al-Arab by Ibn Manzur")
                    .font(.caption).foregroundStyle(.secondary)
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
                .font(.custom(example.kind == "شعر" ? "ArefRuqaa-Bold" : "IBMPlexSansArabic-Medium",
                              size: example.kind == "شعر" ? 20 : 16, relativeTo: .body))
                .arabicBlock()
            if example.kind == "شعر" {
                Text("— " + (example.by ?? "مجهول")).font(.caption).foregroundStyle(.secondary).arabicBlock()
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
                .font(.custom("IBMPlexSansArabic-Medium", size: 16, relativeTo: .body))
                .arabicBlock()
            // Any story whose chain is not sahih says so plainly, in the reader's language.
            Label(model.lang.isArabic ? "رواية لغوية يذكرها ابن منظور، ولم يثبت لها سند صحيح"
                                      : "A story Ibn Manzur tells; its chain is not sahih",
                  systemImage: "exclamationmark.triangle")
                .font(.caption.weight(.semibold))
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
                        .font(i % 2 == 1 ? .custom("ArefRuqaa-Bold", size: 20, relativeTo: .body)
                                         : .custom("IBMPlexSansArabic-Medium", size: 17, relativeTo: .body))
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
                Text(item.root).font(.custom("ArefRuqaa-Bold", size: 22, relativeTo: .title3)).arabicBlock()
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
                .font(.custom("ArefRuqaa-Bold", size: 26, relativeTo: .title2))
                .foregroundStyle(AyahGreen.green)
            Text(leaf.t)
                .font(.custom("IBMPlexSansArabic-SemiBold", size: 14, relativeTo: .caption))
                .foregroundStyle(AyahGreen.grey)
            if let note = Usage.note(leaf.t) {
                Text("متى تستعمله؟ " + note)
                    .font(.custom("IBMPlexSansArabic-Medium", size: 16, relativeTo: .body))
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let example {
                Divider()
                Text("مثال").font(.custom("IBMPlexSansArabic-SemiBold", size: 13, relativeTo: .caption)).foregroundStyle(AyahGreen.grey)
                Text("«\(example)»")
                    .font(.custom("ArefRuqaa-Bold", size: 18, relativeTo: .body))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(width: 280, alignment: .leading)
        .environment(\.layoutDirection, .rightToLeft)
    }
}
