import SwiftUI

struct DrawerEditor: View {
    let book: Cabinet
    let initial: Drawer
    @ObservedObject var store: DrawerStore
    let finished: () -> Void
    @State private var confirming = false
    @FocusState private var focusTitle: Bool

    func field(_ key: WritableKeyPath<Drawer,String>) -> Binding<String> {
        Binding(get: { initial[keyPath: key] },
                set: { value in store.update { $0.draft?[keyPath: key] = value } })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Title")
                    TextField("Drawer title", text: field(\.title))
                        .focused($focusTitle).textFieldStyle(.plain).padding(9)
                        .background(Color.recess, in: RoundedRectangle(cornerRadius: 7))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Group")
                    HStack(spacing: 2) {
                        TextField("General", text: field(\.group)).textFieldStyle(.plain)
                        if !book.items.isEmpty {
                            Menu {
                                ForEach(book.shelves("")) { shelf in
                                    Button(shelf.id) { store.update { $0.draft?.group = shelf.id } }
                                }
                            } label: { Image(systemName: "chevron.down") }
                            .menuStyle(.borderlessButton).menuIndicator(.hidden)
                            .frame(width: 23, height: 20).accessibilityLabel("Choose a group")
                        }
                    }.padding(8).background(Color.recess, in: RoundedRectangle(cornerRadius: 7))
                }
            }
            Text("Text to copy")
            TextEditor(text: field(\.text))
                .scrollContentBackground(.hidden)
                .font(.system(size: 15)).foregroundStyle(Color.ink)
                .environment(\.colorScheme, .light)
                .padding(10).background(tagPaper, in: RoundedRectangle(cornerRadius: 7))
            HStack(spacing: 14) {
                if confirming {
                    Text("Delete this drawer?").fontWeight(.medium)
                    Spacer()
                    Button("Keep") { confirming = false }
                    Button("Delete") { store.update { $0.remove(initial.id) } }
                        .buttonStyle(GoldButton())
                } else {
                    if book.items.contains(where: { $0.id == initial.id }) {
                        Button { confirming = true } label: {
                            Image(systemName: "trash").frame(width: 28, height: 28)
                        }.accessibilityLabel("Delete drawer").help("Delete drawer")
                    }
                    Spacer()
                    Button("Cancel") { store.update { $0.draft = nil } }
                    Button("Save drawer") {
                        store.update { $0.commit() }
                        finished()
                    }
                    .buttonStyle(GoldButton()).keyboardShortcut("s")
                    .disabled(!initial.valid).opacity(initial.valid ? 1 : 0.55)
                }
            }.buttonStyle(.plain).frame(height: 34)
        }
        .font(.system(size: 14))
        .onAppear { focusTitle = true }
    }
}
