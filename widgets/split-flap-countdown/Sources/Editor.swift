import SwiftUI

struct EventEditor: View {
    let item: Departure
    let editing: Bool
    let today: Day
    let failed: Bool
    let store: BoardStore
    @State private var deleting = false
    @FocusState private var focused: Bool

    private func change(_ date: Day) {
        store.update { $0.draft?.date = date }
    }

    private func menu(_ label: String, _ choices: ClosedRange<Int>, _ value: Int,
                      title: @escaping (Int) -> String = { String($0) },
                      action: @escaping (Int) -> Void) -> some View {
        Menu {
            ForEach(choices, id: \.self) { n in
                Button { action(n) } label: {
                    if n == value { Label(title(n), systemImage: "checkmark") }
                    else { Text(verbatim: title(n)) }
                }
            }
        } label: {
            Label(title(value), systemImage: "chevron.up.chevron.down")
        }
        .menuStyle(.borderlessButton).menuIndicator(.hidden)
        .padding(.horizontal, 10).frame(maxWidth: .infinity, minHeight: 34)
        .background(Color.housing, in: RoundedRectangle(cornerRadius: 6))
        .overlay(RoundedRectangle(cornerRadius: 6).stroke(.white.opacity(0.14)))
        .accessibilityLabel(label).accessibilityValue(title(value))
    }

    var body: some View {
        let date = item.date
        let past = date < today
        VStack(alignment: .leading, spacing: 16) {
            Text(deleting ? "Delete event?" : editing ? "Edit event" : "Add event")
                .font(.system(size: 21, weight: .bold))
            Rectangle().fill(Color.signal).frame(height: 1)
            if deleting {
                let original = store.board.events.first { $0.id == item.id }?.name ?? item.trimmed
                Text("Remove “\(original)” from the board? This can’t be undone.")
                    .font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 7) {
                    HStack {
                        Text("Event name")
                        Spacer()
                        Text("\(item.name.uppercased().count) / 16").monospacedDigit().foregroundStyle(Color.secondaryInk)
                    }
                    TextField("Holiday or launch", text: Binding(get: { item.name }, set: { input in
                        store.update { $0.draft?.name = Departure.limited(input) }
                    }))
                    .textFieldStyle(.plain).focused($focused)
                    .font(.system(size: 16)).padding(10)
                    .background(Color.housing, in: RoundedRectangle(cornerRadius: 6))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(focused ? Color.signal : .white.opacity(0.16)))
                    .accessibilityLabel("Event name, up to 16 letters")
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Event date")
                    HStack(spacing: 8) {
                        menu("Day", 1...date.monthLength, date.day) { change(date.changing(day: $0)) }
                        menu("Month", 1...12, date.month, title: { Day.months[$0-1] }) { change(date.changing(month: $0)) }
                        menu("Year", min(today.year, date.year)...max(date.year, min(9999,today.year+99)), date.year) {
                            change(date.changing(year: $0))
                        }
                    }
                    let n = today.until(date)
                    Text(failed ? "Draft unsaved. Retry saving from the board." :
                          past ? "This date has passed." : n == 0 ? "Today" :
                          "\(date.weekday) · \(n) day\(n == 1 ? "" : "s") left")
                        .foregroundStyle(past || failed ? Color.signal : .secondaryInk)
                }
            }
            HStack(spacing: 16) {
                if editing && !deleting {
                    Button {
                        deleting = true
                    } label: {
                        Label("Delete", systemImage: "trash").foregroundStyle(Color(red: 1, green: 0.57, blue: 0.5))
                    }
                }
                Spacer()
                Button("Cancel") {
                    if deleting { deleting = false }
                    else { store.update { $0.draft = nil } }
                }.keyboardShortcut(.cancelAction)
                let disabled = !deleting && (item.trimmed.isEmpty || (past && !editing))
                Button {
                    if deleting { store.update { $0.deleteDraftEvent() } }
                    else { store.update { $0.commit() } }
                } label: {
                    Text(deleting ? "Delete" : editing ? "Save" : "Add event")
                        .font(.system(size: 14, weight: .bold)).foregroundStyle(Color.housing)
                        .frame(width: 100, height: 34)
                        .background(deleting ? Color(red: 1, green: 0.57, blue: 0.5) : .signal, in: RoundedRectangle(cornerRadius: 7))
                        .opacity(disabled ? 0.42 : 1)
                }
                .disabled(disabled).keyboardShortcut(.defaultAction)
            }
        }
        .font(.system(size: 14, weight: .medium))
        .padding(22).frame(width: 390)
        .background(Color(white: 0.145), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.18)))
        .shadow(color: .black.opacity(0.4), radius: 20)
        .onAppear { focused = true }
    }
}
