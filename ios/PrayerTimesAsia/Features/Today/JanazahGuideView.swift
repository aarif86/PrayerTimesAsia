import SwiftUI

/// How to pray Salat Janazah. Short steps first. "Show more" gives Arabic, rumi and the meaning of each part.
/// Texts live in Core/JanazahText.swift (same in every language). Words around them come from the word list.
struct JanazahGuideView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var more = false
    @State private var gender: JanazahText.Gender = .group
    /// Step 3 has two choices: the short dua, or the full one.
    @State private var fullDua = false
    /// Step 4 has two choices: the recommended dua, or a simple one most people know.
    @State private var simple = false

    private var gold: Color { Color(red: 0.886, green: 0.714, blue: 0.353) }
    private var goldText: Color { scheme == .dark ? gold : Color(red: 0.48, green: 0.34, blue: 0.04) }

    private var shortSteps: [(String, String)] {
        [(W("janazah.s1t"), W("janazah.s1n")), (W("janazah.s2t"), W("janazah.s2n")), (W("janazah.s3t"), W("janazah.s3n")),
         (W("janazah.s4t"), W("janazah.s4n")), (W("janazah.s5t"), W("janazah.s5n"))]
    }

    private struct FullStep { let n: String, title: String, line: JanazahText.Line, meaning: String }
    private var fullSteps: [FullStep] {
        [FullStep(n: "1", title: W("janazah.s1t"), line: JanazahText.fatihah, meaning: W("janazah.m1")),
         FullStep(n: "2", title: W("janazah.s2t"), line: JanazahText.selawat, meaning: W("janazah.m2")),
         FullStep(n: "3", title: W("janazah.s3t"), line: fullDua ? JanazahText.deceased(gender) : JanazahText.short(gender),
                  meaning: fullDua ? W("janazah.m3") : W("janazah.m3short")),
         FullStep(n: "4", title: W("janazah.s4t"), line: simple ? JanazahText.alt : JanazahText.all(gender),
                  meaning: simple ? W("janazah.altm") : W("janazah.m4")),
         FullStep(n: "5", title: W("janazah.s5t"), line: JanazahText.salam, meaning: W("janazah.m5"))]
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(W("janazah.intro")).font(.subheadline).foregroundStyle(.secondary)
                    VStack(spacing: 0) {
                        ForEach(Array(shortSteps.enumerated()), id: \.offset) { i, step in
                            HStack(alignment: .top, spacing: 12) {
                                badge("\(i + 1)")
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.0).font(.body.weight(.semibold))
                                    Text(step.1).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.vertical, 12)
                            if i < shortSteps.count - 1 { Divider() }
                        }
                    }
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) { more.toggle() }
                    } label: {
                        Text(more ? W("janazah.less") : W("janazah.more"))
                            .font(.body.weight(.semibold)).foregroundStyle(.primary)
                            .frame(maxWidth: .infinity).padding(.vertical, 12)
                            .background(gold.opacity(0.22), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    if more { fullVersion }
                }
                .padding(20)
            }
            .navigationTitle(W("janazah.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { dismiss() } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }
                }
            }
        }
        .presentationDetents([.large])
    }

    @ViewBuilder
    private var fullVersion: some View {
        VStack(alignment: .leading, spacing: 0) {
            Picker("", selection: $gender) {
                Text(W("janazah.group")).tag(JanazahText.Gender.group)
                Text(W("janazah.man")).tag(JanazahText.Gender.man)
                Text(W("janazah.woman")).tag(JanazahText.Gender.woman)
            }
            .pickerStyle(.segmented)
            .padding(.bottom, 8)
            ForEach(fullSteps, id: \.n) { step in
                stepBlock(badgeText: step.n, title: step.title, line: step.line, meaning: step.meaning)
                if step.n != "5" { Divider() }
            }
            Text(W("janazah.source")).font(.caption).foregroundStyle(.secondary).padding(.top, 10)
        }
    }

    /// Arabic, rumi and meaning, one under the other.
    @ViewBuilder
    private func lineText(_ line: JanazahText.Line, meaning: String) -> some View {
        // fixedSize: without it iOS measures tall Arabic lines short and ends a long dua in "…".
        Text(line.ar).font(.system(size: 22)).lineSpacing(8)
            .multilineTextAlignment(.trailing)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .trailing)
        Text(line.ru).font(.body.weight(.semibold)).fixedSize(horizontal: false, vertical: true)
        Text(meaning).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }

    private func stepBlock(badgeText: String, title: String, line: JanazahText.Line, meaning: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            badge(badgeText)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.footnote.weight(.semibold)).foregroundStyle(goldText)
                if badgeText == "3" {
                    Picker("", selection: $fullDua) {
                        Text(W("janazah.short")).tag(false)
                        Text(W("janazah.full")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.vertical, 4)
                }
                if badgeText == "4" {
                    Picker("", selection: $simple) {
                        Text(W("janazah.recommended")).tag(false)
                        Text(W("janazah.simple")).tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .padding(.vertical, 4)
                }
                if badgeText == "1" {
                    Text(W("niat.title")).font(.subheadline.weight(.semibold)).padding(.top, 4)
                    lineText(JanazahText.niat(gender), meaning: W("janazah.niatm"))
                    Text(W("niat.heart")).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text(W("janazah.fatihah")).font(.subheadline.weight(.semibold)).padding(.top, 8)
                }
                lineText(line, meaning: meaning)
            }
        }
        .padding(.vertical, 14)
    }

    private func badge(_ text: String) -> some View {
        Text(text).font(.footnote.weight(.bold)).foregroundStyle(goldText)
            .frame(width: 28, height: 28)
            .background(gold.opacity(0.18), in: Circle())
    }
}
