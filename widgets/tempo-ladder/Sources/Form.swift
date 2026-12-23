import SwiftUI

struct PassageForm: View {
    @ObservedObject var studio: Studio
    let passages: [Passage]
    let draft: Draft

    func binding(_ path: WritableKeyPath<Draft,String>) -> Binding<String> {
        Binding(get: { draft[keyPath: path] }, set: { input in
            var next = studio.book.draft ?? draft
            next[keyPath: path] = String(input.prefix(path == \.name ? 256 : 16))
            studio.form(next)
        })
    }

    func number(_ title: String, _ path: WritableKeyPath<Draft,String>, _ range: ClosedRange<Int>) -> some View {
        let field = binding(path)
        let number = Int(field.wrappedValue)
        let base = min(range.upperBound, max(range.lowerBound, number ?? range.lowerBound))
        let valid = number.map(range.contains) == true
        return HStack(spacing: 9) {
            Text(title).font(.system(size: 14, weight: .medium))
            Text("\(range.lowerBound)–\(range.upperBound)").font(.caption).foregroundStyle(Color.parchment)
            Spacer()
            Button { field.wrappedValue = String(max(range.lowerBound, base - 1)) } label: {
                Image(systemName: "minus").frame(width: 30, height: 32)
            }
            .accessibilityLabel("Decrease \(title)").disabled(valid && base == range.lowerBound)
            TextField("", text: field)
                .textFieldStyle(.plain).multilineTextAlignment(.center)
                .foregroundStyle(valid ? Color.ivory : Color(0xFFB397))
                .font(.system(size: 16, weight: .semibold)).monospacedDigit()
                .frame(width: 56,height: 32)
                .background(.black.opacity(0.30), in: RoundedRectangle(cornerRadius: 7))
                .accessibilityLabel(title)
            Button { field.wrappedValue = String(min(range.upperBound, base + 1)) } label: {
                Image(systemName: "plus").frame(width: 30,height: 32)
            }
            .accessibilityLabel("Increase \(title)").disabled(valid && base == range.upperBound)
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 10).frame(height: 44)
        .background(Color.ivory.opacity(0.055), in: RoundedRectangle(cornerRadius: 10))
    }

    var body: some View {
        let editing = draft.editing != nil
        let warning = draft.warning(passages)
        HStack(spacing: 18) {
            Instrument(tempo: draft.settings?.start ?? 60).frame(width: 91, height: 112)
            VStack(alignment: .leading, spacing: 6) {
                Text(editing ? "Edit passage" : passages.isEmpty ? "Your first passage" : "New passage")
                    .font(.system(size: 19, weight: .bold, design: .serif))
                Text(editing ? "Changing the start resets the tempo. Your fastest tempo and daily history stay saved." : "Three clean repetitions in a row move you up a step. One messy repetition takes you down a step.")
                    .font(.system(size: 13)).foregroundStyle(Color.parchment)
                    .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }
        VStack(alignment: .leading, spacing: 5) {
            Text("Passage name").font(.system(size: 13, weight: .medium))
            TextField("Name a passage or bar range",text: binding(\.name))
                .textFieldStyle(.plain).padding(.horizontal, 12).frame(height: 36)
                .background(.black.opacity(0.22), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(Color.gold.opacity(0.35)))
        }
        VStack(spacing: 6) {
            number("Start BPM", \.start, 20...300)
            number("Goal BPM", \.goal, 20...300)
            number("Step size", \.step, 1...280)
            number("Beats per bar", \.beats, 1...16)
        }
        Spacer(minLength: 0)
        VStack(spacing: 9) {
            Text(warning ?? "Press Start when you’re ready to hear the clicks.")
                .font(.system(size: 12)).foregroundStyle(Color.parchment)
            Button(editing ? "Save changes" : "Add passage") { studio.commit() }
                .buttonStyle(StudioButton(filled: true,height: 40))
                .disabled(warning != nil).keyboardShortcut(.defaultAction)
        }
    }
}
