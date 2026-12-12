import SwiftUI

/// Makes the date on the Prayer screen look like what it is, a button that opens the calendar:
/// a soft gold outline on today's date, and one quiet note on the third day of use.
/// No counting, no scores, nothing that comes back after it is dismissed.

extension View {
    /// Soft gold outline around the date when it is today (the tap opens the calendar).
    func calendarDatePill(_ active: Bool) -> some View { modifier(CalendarDatePill(active: active)) }
    /// One-time note pointing at the date, on the third day of use.
    func calendarHint(active: Bool) -> some View { modifier(CalendarHint(active: active)) }
}

private struct CalendarDatePill: ViewModifier {
    let active: Bool
    func body(content: Content) -> some View {
        content
            .padding(.horizontal, active ? 12 : 0)
            .padding(.vertical, active ? 5 : 0)
            .overlay {
                if active {
                    RoundedRectangle(cornerRadius: 16).strokeBorder(Theme.gold.opacity(0.85), lineWidth: 1.5)
                }
            }
    }
}

private struct CalendarHint: ViewModifier {
    let active: Bool
    /// Seconds since 1970 when the Prayer screen was first seen.
    @AppStorage("calendarHint.firstSeen") private var firstSeen: Double = 0
    /// Set once the note was shown and closed, or the calendar was opened by hand.
    @AppStorage("calendarHint.done") private var done = false
    @State private var show = false

    func body(content: Content) -> some View {
        content
            .popover(isPresented: $show, arrowEdge: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text(W("calendar.hint")).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                    Button(W("calendar.hintGot")) { show = false }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accentText)
                }
                .padding(16)
                .frame(maxWidth: 280, alignment: .leading)
                .presentationCompactAdaptation(.popover)
            }
            .onChange(of: show) { _, now in if !now { done = true } }
            // The calendar was opened: never leave the note up over the sheet.
            .onChange(of: done) { _, isDone in if isDone { show = false } }
            .task {
                if firstSeen == 0 { firstSeen = Date.now.timeIntervalSince1970 }
                guard active, !done, Date.now.timeIntervalSince1970 - firstSeen >= 3 * 86_400 else { return }
                try? await Task.sleep(for: .seconds(1.5))
                // Check again after the pause: the calendar may have been opened meanwhile.
                if !Task.isCancelled, !done { show = true }
            }
    }
}
