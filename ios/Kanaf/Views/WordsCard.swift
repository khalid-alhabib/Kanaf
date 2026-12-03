import SwiftUI

/// A بيت, a hadith or a saying, set in Ruqaa. Always shown in Arabic, as written.
struct WordsView: View {
    let words: Verse

    var body: some View {
        VStack(spacing: 6) {
            if words.poet.hasPrefix("قال") {
                Text(words.poet + ":")
                    .font(.custom("IBMPlexSansArabic-SemiBold", size: 14))
                    .foregroundStyle(Palette.muted)
            }
            if words.isHadith {
                Text("قال رسول الله ﷺ")
                    .font(.custom("IBMPlexSansArabic-SemiBold", size: 14))
                    .foregroundStyle(Palette.muted)
            }
            if words.isVerse {
                // صدر and عجز side by side when they fit, stacked on a narrow phone.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 28) { half(words.first); half(words.second) }
                    VStack(spacing: 2) { half(words.first); half(words.second) }
                }
            } else {
                half(words.isHadith ? "«\(words.first)»" : words.first)
            }
            if !words.poet.hasPrefix("قال") {
                Text(words.poet)
                    .font(.custom("IBMPlexSansArabic-Medium", size: 14))
                    .foregroundStyle(Palette.muted)
            }
        }
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, .rightToLeft)
    }

    private func half(_ text: String) -> some View {
        Text(text)
            .font(.custom("ArefRuqaa-Bold", size: 24))
            .foregroundStyle(Palette.ink)
            .multilineTextAlignment(.center)
            .lineSpacing(4)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// "Today's words": one verse or hadith a day.
struct WordsCard: View {
    @Environment(AppModel.self) private var model
    let words: Verse

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(model.t("todays_words"))
                .font(KFont.title(22, model.lang))
                .foregroundStyle(Palette.ink)
            WordsView(words: words)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.rule, lineWidth: 1))
    }
}

/// Shown once when your friend has nudged you.
struct NudgeCard: View {
    @Environment(AppModel.self) private var model
    let nudge: Nudge
    let onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(model.t("nudge_from", Strings.player(nudge.from, model.lang)))
                    .font(KFont.text(17, model.lang, bold: true))
                    .foregroundStyle(Palette.ink)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Palette.muted).frame(width: 44, height: 44)
                }
                .accessibilityLabel(model.t("cancel"))
            }
            if let message = nudge.message, !message.isEmpty {
                Text(message)
                    .font(KFont.text(18, model.lang, bold: true))
                    .foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                WordsView(words: nudge.verse)
            }
        }
        .padding(.horizontal, 16).padding(.bottom, 16).padding(.top, 6)
        .background(Palette.surface, in: RoundedRectangle(cornerRadius: 16))
        .overlay(alignment: .leading) {
            UnevenRoundedRectangle(topLeadingRadius: 16, bottomLeadingRadius: 16).fill(Colorway.of(index: 1).base).frame(width: 6)
        }
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Palette.rule, lineWidth: 1))
    }
}
