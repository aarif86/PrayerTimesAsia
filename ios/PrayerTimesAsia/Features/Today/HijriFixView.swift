import SwiftUI

/// "Date looks a day off?" Moves the Hijri date by up to two days. Where the local religious
/// authority publishes the date there is nothing to correct, so it says so instead.
struct HijriFixView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            List {
                Section {
                    Text(model.hijriLabel(.now)).font(.title3.weight(.semibold))
                }
                if model.hijriIsPublished(.now) {
                    Section { Text(W("hijriFix.published")).font(.footnote).foregroundStyle(.secondary) }
                } else {
                    Section {
                        Stepper(value: $model.prefs.hijriAdjustment, in: -2...2) {
                            LabeledContent(W("settings.hijriDate"),
                                           value: model.prefs.hijriAdjustment == 0 ? W("settings.sameDay") : String(format: "%+d", model.prefs.hijriAdjustment))
                        }
                        .frame(minHeight: 44)
                    } footer: {
                        Text(W("hijriFix.note"))
                    }
                }
            }
            .navigationTitle(W("hijriFix.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .presentationDetents([.medium])
    }
}
