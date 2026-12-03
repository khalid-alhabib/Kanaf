import SwiftUI

/// The word of the day: the root at the top, the words that grow from it below, then the challenge.
struct WordOfDayCard: View {
    @Environment(AppModel.self) private var model
    let word: Word
    @State private var done = Words.doneToday

    var body: some View {
        VStack(spacing: 14) {
            Text(model.lang.isArabic ? "كلمة اليوم" : "Word of the day")
                .font(KFont.title(22, model.lang)).foregroundStyle(Palette.muted)
                .frame(maxWidth: .infinity, alignment: .leading)

            tree.environment(\.layoutDirection, .rightToLeft)

            VStack(spacing: 4) {
                Text(word.meaning)
                    .font(.custom("IBMPlexSansArabic-Medium", size: 16))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(Palette.ink)
                    .environment(\.layoutDirection, .rightToLeft)
                if !model.lang.isArabic {
                    Text(word.english).font(.system(size: 14)).italic().foregroundStyle(Palette.muted)
                }
                Text("لسان العرب لابن منظور، بتصرّف")
                    .font(.custom("IBMPlexSansArabic-Medium", size: 12)).foregroundStyle(Palette.muted)
            }

            challenge
        }
        .padding(16)
        .kanafGlass(in: RoundedRectangle(cornerRadius: 22))
    }

    private var tree: some View {
        VStack(spacing: 0) {
            // The word, its root letters and its pattern.
            Text(word.word).font(.custom("ArefRuqaa-Bold", size: 46)).foregroundStyle(Palette.ink)
            HStack(spacing: 6) {
                ForEach(word.root, id: \.self) { letter in
                    Text(letter)
                        .font(.custom("ArefRuqaa-Bold", size: 22))
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Colorway.of(index: 0).deep, in: Circle())
                }
            }
            Text((model.lang.isArabic ? "الجذر · الوزن " : "root · pattern ") + word.pattern)
                .font(.custom("IBMPlexSansArabic-Medium", size: 13)).foregroundStyle(Palette.muted)
                .padding(.top, 6)
            // The trunk, then the branches.
            Rectangle().fill(Palette.rule).frame(width: 2, height: 16).padding(.top, 6)
            Rectangle().fill(Palette.rule).frame(height: 2).padding(.horizontal, 40)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 8)], spacing: 8) {
                ForEach(word.branches, id: \.word) { branch in
                    VStack(spacing: 2) {
                        Text(branch.word).font(.custom("ArefRuqaa-Bold", size: 22)).foregroundStyle(Palette.ink)
                        Text(branch.gloss).font(.custom("IBMPlexSansArabic-Medium", size: 12)).foregroundStyle(Palette.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 64)
                    .background(Colorway.of(index: 0).tint, in: RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(.top, 10)
        }
    }

    private var challenge: some View {
        let peach = Colorway.of(index: 1)
        return VStack(spacing: 10) {
            Text(word.doIt ? (model.lang.isArabic ? "افعلها اليوم" : "Do it today")
                           : (model.lang.isArabic ? "اتركها اليوم" : "Stop it today"))
                .font(KFont.title(20, model.lang)).foregroundStyle(peach.text)
            Text(model.lang.isArabic ? word.challengeAr : word.challengeEn)
                .font(KFont.text(17, model.lang, bold: true)).foregroundStyle(Palette.ink)
                .multilineTextAlignment(.center)
            Button {
                done.toggle(); Words.doneToday = done
                if done { UINotificationFeedbackGenerator().notificationOccurred(.success) }
            } label: {
                Label(done ? (model.lang.isArabic ? "تمّ" : "Done")
                           : (model.lang.isArabic ? "فعلتها" : "I did it"),
                      systemImage: done ? "checkmark.circle.fill" : "circle")
                    .font(KFont.text(16, model.lang, bold: true))
                    .foregroundStyle(done ? .white : peach.text)
                    .padding(.horizontal, 18).frame(minHeight: 44)
                    .background(done ? peach.deep : Palette.surface, in: Capsule())
                    .overlay(Capsule().stroke(peach.base, lineWidth: 1.5))
            }
            .buttonStyle(PressDown())
            .sensoryFeedback(.selection, trigger: done)
        }
        .frame(maxWidth: .infinity)
        .padding(14)
        .background(peach.tint, in: RoundedRectangle(cornerRadius: 16))
    }
}
