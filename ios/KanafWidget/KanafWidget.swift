import SwiftUI
import WidgetKit

/// Lock Screen and Home Screen widget: «دوّن» in Ruqaa and your streak. Tapping it opens «دوّن» to log a habit.
/// It shows only a number, nothing about your habits, so it is safe on a locked phone.
struct KanafEntry: TimelineEntry {
    let date: Date
    let streak: Int
    let doneToday: Bool
    var known = true
}

struct KanafProvider: TimelineProvider {
    func placeholder(in context: Context) -> KanafEntry { KanafEntry(date: .now, streak: 7, doneToday: false) }
    func getSnapshot(in context: Context, completion: @escaping (KanafEntry) -> Void) { completion(current()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<KanafEntry>) -> Void) {
        // The app refreshes it whenever the streak changes; also look again just after midnight.
        let midnight = Calendar.current.startOfDay(for: .now.addingTimeInterval(86_400)).addingTimeInterval(60)
        completion(Timeline(entries: [current()], policy: .after(midnight)))
    }
    private func current() -> KanafEntry {
        KanafEntry(date: .now, streak: WidgetShare.streak, doneToday: WidgetShare.doneToday, known: WidgetShare.known)
    }
}

struct KanafWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: KanafEntry

    private var word: some View { Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 22)) }
    private var flame: String { entry.doneToday ? "checkmark.circle.fill" : "flame.fill" }

    var body: some View {
        switch family {
        case .accessoryInline:
            if entry.known { Label("دوّن \(entry.streak)", systemImage: flame) } else { Label("دوّن", systemImage: "flame.fill") }
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                if entry.known {
                    VStack(spacing: -2) {
                        Text("\(entry.streak)").font(.system(size: 22, weight: .bold, design: .rounded))
                            .contentTransition(.numericText())
                        Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 13))
                    }
                } else {
                    Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 18))
                }
            }
        case .accessoryRectangular:
            HStack(spacing: 10) {
                Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 30)).minimumScaleFactor(0.5)
                Spacer(minLength: 0)
                if entry.known {
                    Label("\(entry.streak)", systemImage: flame)
                        .font(.system(size: 22, weight: .bold, design: .rounded))
                }
            }
            .environment(\.layoutDirection, .rightToLeft)
        default:
            VStack(spacing: 6) {
                Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 44)).minimumScaleFactor(0.5)
                if entry.known {
                    Label("\(entry.streak)", systemImage: flame)
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(entry.doneToday ? .green : .orange)
                }
            }
        }
    }
}

/// Everything the extension shows: the streak widget, and the «ضد» race Live Activity (Dynamic Island).
@main
struct KanafWidgets: WidgetBundle {
    var body: some Widget {
        KanafWidget()
        RaceLiveActivity()
    }
}

struct KanafWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KanafWidget", provider: KanafProvider()) { entry in
            KanafWidgetView(entry: entry)
                .containerBackground(for: .widget) { Color.clear }
                .widgetURL(URL(string: "kanaf://log"))   // tap: open straight to logging a habit
        }
        .configurationDisplayName("دوّن")
        .description("سلسلتك في كنف")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall])
    }
}
