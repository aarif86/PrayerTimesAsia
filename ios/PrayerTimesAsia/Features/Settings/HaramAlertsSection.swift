import SwiftUI

/// Masjidil Haram, Masjid Nabawi and Masjid Quba only: the first call (tahajjud, not at Quba) and "jamaah soon" alerts. On by default,
/// each has its own switch to turn off. Shows nothing anywhere else.
struct HaramAlertsSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        if let place = model.activePlace, let site = HaramJamaah.site(at: place.coordinates) {
            Section {
                Toggle(isOn: $model.prefs.haramCard) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("haram.setCard"))
                        Text(W("haram.setCardNote")).font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if site != .quba {
                    Toggle(isOn: $model.prefs.haramFirstCallAlert) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(W("haram.setFirst"))
                            Text(W("haram.setFirstNote")).font(.footnote).foregroundStyle(.secondary)
                        }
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
                VStack(alignment: .leading, spacing: 6) {
                    Text(W("haram.setFoot"))
                    if !LiveCountdown.isAvailable { Text(W("haram.lockOff")) }
                    else if let why = LiveCountdown.haramError { Text(W("haram.lockErr", ["why": why])) }
                }
            }
            .onChange(of: model.prefs.haramCard) { _, _ in LiveCountdown.refresh(model, force: true) }
            .onChange(of: model.prefs.haramFirstCallAlert) { _, _ in model.scheduleNotifications() }
            .onChange(of: model.prefs.haramSoonAlert) { _, _ in model.scheduleNotifications() }
        }
    }
}
