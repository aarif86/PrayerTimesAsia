import SwiftUI

/// Masjidil Haram and Masjid Nabawi only: the first call (tahajjud) and "jamaah soon" alerts. On by default,
/// each has its own switch to turn off. Shows nothing anywhere else.
struct HaramAlertsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        if let place = model.activePlace, HaramJamaah.site(at: place.coordinates) != nil {
            Section {
                Toggle(isOn: $model.prefs.haramFirstCallAlert) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("haram.setFirst"))
                        Text(W("haram.setFirstNote")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Toggle(isOn: $model.prefs.haramSoonAlert) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("haram.setSoon"))
                        Text(W("haram.setSoonNote")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text(W("haram.setGroup"))
            } footer: {
                Text(W("haram.setFoot"))
            }
            .onChange(of: model.prefs.haramFirstCallAlert) { _, _ in model.scheduleNotifications() }
            .onChange(of: model.prefs.haramSoonAlert) { _, _ in model.scheduleNotifications() }
        }
    }
}
