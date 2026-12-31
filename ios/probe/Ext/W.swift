import SwiftUI
import WidgetKit
struct E: TimelineEntry { let date: Date }
struct P: TimelineProvider {
    func placeholder(in c: Context) -> E { E(date: .now) }
    func getSnapshot(in c: Context, completion: @escaping (E) -> Void) { completion(E(date: .now)) }
    func getTimeline(in c: Context, completion: @escaping (Timeline<E>) -> Void) { completion(Timeline(entries: [E(date: .now)], policy: .never)) }
}
struct V: View {
    let e: E
    var body: some View {
        let u = e.date.addingTimeInterval(5660) // 1h 34m 20s
        let ms = Locale(identifier: "ms"), ar = Locale(identifier: "ar")
        VStack(alignment: .leading, spacing: 1) {
            Text(timerInterval: e.date...u, countsDown: true)
            HStack { Text("A"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow)) } //A
            HStack { Text("B"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .awayFromZero))) } //B
            HStack { Text("C"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .condensedAbbreviated, fractionalPart: .hide(rounded: .up))) } //C
            HStack { Text("D"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow, fractionalPart: .hide(rounded: .down))) } //D
            HStack { Text("E"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow).locale(ms)) } //E
            HStack { Text("F"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow).locale(ar)) } //F
            HStack { Text("G"); Text(.dateRange(endingAt: u), format: .components(style: .narrow, fields: [.hour, .minute])) } //G
            HStack { Text("H"); Text(.dateRange(endingAt: u), format: .components(style: .condensedAbbreviated, fields: [.hour, .minute])) } //H
        }
        .font(.system(size: 15)).multilineTextAlignment(.leading)
    }
}
struct V2: View {
    let e: E
    var body: some View {
        let u = e.date.addingTimeInterval(5660)
        VStack(alignment: .leading, spacing: 1) {
            HStack { Text("I"); Text(.currentDate, format: .offset(to: u, allowedFields: [.hour, .minute], maxFieldCount: 2, sign: .never)) } //I
            HStack { Text("J"); Text(.currentDate, format: .offset(to: u, allowedFields: [.hour, .minute], maxFieldCount: 2, sign: .never)).environment(\.locale, Locale(identifier: "ms")) } //J
            HStack { Text("K"); Text(.currentDate, format: .reference(to: u, allowedFields: [.hour, .minute], maxFieldCount: 2)) } //K
            HStack { Text("L"); Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow)); Text("left") } //L
            Text("M ") + Text(.durationOffset(to: u), format: .units(allowed: [.hours, .minutes], width: .narrow)) + Text(" left") //M
        }.font(.system(size: 15))
    }
}
@main struct B: WidgetBundle { var body: some Widget { W() } }
struct W: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "probe", provider: P()) { e in VStack(alignment: .leading, spacing: 1) { V(e: e); V2(e: e) }.containerBackground(.white, for: .widget) }
            .configurationDisplayName("Day strip").description("probe").supportedFamilies([.systemLarge])
    }
}
