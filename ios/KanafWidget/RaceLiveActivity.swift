import ActivityKit
import SwiftUI
import WidgetKit

/// The «ضد» race in the Dynamic Island and on the Lock Screen.
/// When someone scores, it shines: a bright gold border, sparkles added, and the news in gold.
struct RaceLiveActivity: Widget {
    static let gold = Color(red: 1.0, green: 0.80, blue: 0.25)
    static let mine = Color(red: 0.65, green: 0.89, blue: 0.83)      // mint, on the island's black
    static let theirs = Color(red: 0.97, green: 0.77, blue: 0.63)    // peach

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RaceAttributes.self) { context in
            LockScreenRace(context: context)
                .activityBackgroundTint(Color(red: 0.18, green: 0.17, blue: 0.24))
                .activitySystemActionForegroundColor(.white)
                .widgetURL(URL(string: "kanaf://today"))
        } dynamicIsland: { context in
            let s = context.state, a = context.attributes, shine = s.shining()
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Side(name: a.myName, score: s.myScore, done: s.myDone, color: Self.mine)
                        .padding(.leading, 6)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Side(name: a.theirName, score: s.theirScore, done: s.theirDone, color: Self.theirs)
                        .padding(.trailing, 6)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(a.arabic ? "ضد" : "VS")
                            .font(a.arabic ? .custom("ArefRuqaa-Bold", size: 20) : .system(size: 16, weight: .heavy))
                            .foregroundStyle(.white.opacity(0.85))
                        Label("\(s.streak)", systemImage: "flame.fill")
                            .font(.system(size: 13, weight: .bold)).foregroundStyle(.orange)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    News(state: s, arabic: a.arabic, theirName: a.theirName)
                        .padding(.top, 4)
                }
            } compactLeading: {
                Text("\(s.myScore)")
                    .font(.system(size: 16, weight: .heavy, design: .rounded)).monospacedDigit()
                    .foregroundStyle(Self.mine)
                    .contentTransition(.numericText(value: Double(s.myScore)))
            } compactTrailing: {
                HStack(spacing: 3) {
                    if shine {
                        Image(systemName: "sparkles").foregroundStyle(Self.gold)
                            .shadow(color: Self.gold, radius: 4)
                            .id(s.flashID).transition(.scale.combined(with: .opacity))
                    }
                    Text("\(s.theirScore)")
                        .font(.system(size: 16, weight: .heavy, design: .rounded)).monospacedDigit()
                        .foregroundStyle(Self.theirs)
                        .contentTransition(.numericText(value: Double(s.theirScore)))
                }
            } minimal: {
                if shine {
                    Image(systemName: "sparkles").foregroundStyle(Self.gold).shadow(color: Self.gold, radius: 4)
                } else {
                    Text("\(s.myScore)").font(.system(size: 14, weight: .heavy, design: .rounded)).foregroundStyle(Self.mine)
                }
            }
            .keylineTint(shine ? Self.gold : Self.mine)
            .widgetURL(URL(string: "kanaf://today"))
        }
    }
}

/// One person in the expanded island: score, name, and a tick once they've logged today.
private struct Side: View {
    let name: String, score: Int, done: Bool, color: Color
    var body: some View {
        VStack(spacing: 0) {
            Text("\(score)")
                .font(.system(size: 34, weight: .heavy, design: .rounded)).monospacedDigit()
                .foregroundStyle(color)
                .contentTransition(.numericText(value: Double(score)))
            HStack(spacing: 3) {
                if done { Image(systemName: "checkmark.circle.fill").foregroundStyle(.green) }
                Text(name).lineLimit(1)
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.8))
        }
    }
}

/// The line under the score: what just happened (shining gold), or what today needs.
private struct News: View {
    let state: RaceAttributes.ContentState
    let arabic: Bool
    let theirName: String

    var body: some View {
        let shine = state.shining()
        HStack(spacing: 6) {
            if shine { Image(systemName: "sparkles").foregroundStyle(RaceLiveActivity.gold) }
            Text(line)
                .font(.system(size: 15, weight: shine ? .heavy : .medium))
                .foregroundStyle(shine ? RaceLiveActivity.gold : .white.opacity(0.75))
                .lineLimit(2).multilineTextAlignment(.center)
            if shine { Image(systemName: "sparkles").foregroundStyle(RaceLiveActivity.gold) }
        }
        .shadow(color: shine ? RaceLiveActivity.gold.opacity(0.8) : .clear, radius: 6)
        .id(state.flashID)
        .transition(.push(from: .bottom).combined(with: .opacity))
        .frame(maxWidth: .infinity)
        .environment(\.layoutDirection, arabic ? .rightToLeft : .leftToRight)
    }

    private var line: String {
        if state.shining(), let flash = state.flash { return flash }
        switch (state.myDone, state.theirDone) {
        case (true, true): return arabic ? "سجّلتوا الاثنين اليوم ✓" : "You both logged today ✓"
        case (true, false): return arabic ? "بانتظار \(theirName)" : "Waiting for \(theirName)"
        case (false, true): return arabic ? "\(theirName) سجّل. دورك!" : "\(theirName) logged. Your turn!"
        default: return arabic ? "من يسجّل أولًا اليوم؟" : "Who logs first today?"
        }
    }
}

/// The Lock Screen card: the same race, a little roomier.
private struct LockScreenRace: View {
    let context: ActivityViewContext<RaceAttributes>
    var body: some View {
        let s = context.state, a = context.attributes
        VStack(spacing: 8) {
            HStack {
                Side(name: a.myName, score: s.myScore, done: s.myDone, color: RaceLiveActivity.mine)
                    .frame(maxWidth: .infinity)
                VStack(spacing: 2) {
                    Text(a.arabic ? "ضد" : "VS")
                        .font(a.arabic ? .custom("ArefRuqaa-Bold", size: 22) : .system(size: 18, weight: .heavy))
                        .foregroundStyle(.white.opacity(0.85))
                    Label("\(s.streak)", systemImage: "flame.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(.orange)
                }
                Side(name: a.theirName, score: s.theirScore, done: s.theirDone, color: RaceLiveActivity.theirs)
                    .frame(maxWidth: .infinity)
            }
            News(state: s, arabic: a.arabic, theirName: a.theirName)
        }
        .padding(16)
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(s.shining() ? RaceLiveActivity.gold : .clear, lineWidth: 2))
    }
}
