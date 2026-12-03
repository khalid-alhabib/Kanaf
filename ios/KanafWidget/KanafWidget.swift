import SwiftUI
import WidgetKit

/// Lock Screen and Home Screen widget: just «دوّن» in Ruqaa, a nudge to write today's habit. Tapping it opens the app.
/// It shows nothing personal, so it is safe on a locked phone.
struct KanafEntry: TimelineEntry { let date: Date }

struct KanafProvider: TimelineProvider {
    func placeholder(in context: Context) -> KanafEntry { KanafEntry(date: .now) }
    func getSnapshot(in context: Context, completion: @escaping (KanafEntry) -> Void) { completion(KanafEntry(date: .now)) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<KanafEntry>) -> Void) {
        completion(Timeline(entries: [KanafEntry(date: .now)], policy: .never))   // never changes
    }
}

struct KanafWidgetView: View {
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("دوّن")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 22)).minimumScaleFactor(0.5)
            }
        case .accessoryRectangular:
            Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 34)).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        default:
            Text("دوّن").font(.custom("ArefRuqaa-Bold", size: 56)).minimumScaleFactor(0.5)
        }
    }
}

@main
struct KanafWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "KanafWidget", provider: KanafProvider()) { _ in
            KanafWidgetView()
                .containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("دوّن")
        .description("Kanaf")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline, .systemSmall])
    }
}
