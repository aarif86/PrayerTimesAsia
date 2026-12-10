import SwiftUI

/// Settings, "Show times on my TV": type the 6 letter code from the Apple TV and send the place.
struct TVSendView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var code = ""
    @State private var busy = false
    @State private var sent = false
    @State private var error: String?
    @FocusState private var focused: Bool

    private var place: Place? { model.activePlace }

    var body: some View {
        Form {
            if sent, let place {
                Section {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 48)).foregroundStyle(Brand.duskIndigo)
                        Text(W("phone.tv.sentTitle")).font(.title3.bold())
                        Text(W("phone.tv.sentBody", ["place": place.name])).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                Section { Button(W("phone.tv.done")) { dismiss() }.frame(maxWidth: .infinity) }
            } else {
                Section {
                    Text(W("phone.tv.help"))
                } footer: {
                    Text(W("phone.tv.privacy"))
                }
                Section {
                    TextField(W("phone.tv.codeLabel"), text: $code)
                        .textInputAutocapitalization(.characters).autocorrectionDisabled()
                        .font(.system(.title2, design: .monospaced).weight(.bold))
                        .focused($focused)
                        .onChange(of: code) { _, v in code = TVSend.tidy(v); error = nil }
                        .accessibilityIdentifier("tv-code-field")
                    LabeledContent(W("phone.tv.placeLabel"), value: place?.name ?? W("phone.tv.noPlace"))
                }
                if let error { Section { Text(error).foregroundStyle(.red) } }
                Section {
                    Button {
                        guard let place else { return }
                        busy = true
                        Task {
                            let r = await TVSend.send(place, hijriAdjustment: model.prefs.hijriAdjustment, code: code)
                            busy = false
                            switch r {
                            case .sent: sent = true
                            case .badCode: error = W("phone.tv.badCode")
                            case .offline: error = W("phone.tv.offline")
                            case .busy: error = W("phone.tv.busy")
                            }
                        }
                    } label: {
                        Text(W("phone.tv.send")).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered).tint(Brand.duskIndigo)
                    .disabled(busy || place == nil || !TVSend.isValid(code))
                }
            }
        }
        .navigationTitle(W("phone.tv.row"))
        .onAppear { focused = true }
    }
}
