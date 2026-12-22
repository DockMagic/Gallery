import SwiftUI

extension PlannerPopup {
    var current: Checklist? {
        store.book.lists.first(where:{ $0.id == place.list }) ?? store.book.lists.first
    }
    func changeList(_ id:UUID, _ action:(inout Checklist)->Void) {
        guard let i = store.book.lists.firstIndex(where:{ $0.id == id }) else { return }
        changed()
        confirmList = nil
        action(&store.book.lists[i])
    }
    func newList() {
        let list = Checklist()
        store.book.lists.append(list)
        place.list = list.id
        confirmList = nil
    }
    func listsPage(_ left:Bool) -> some View {
        VStack(alignment:.leading,spacing:12) {
            if left {
                HStack {
                    Text("My lists").font(serif(25,bold:true))
                    Spacer()
                    Button(action:newList) { Label("New list",systemImage:"plus.circle").foregroundStyle(Color.brick) }
                }.frame(height:44)
                Rule()
                if current == nil { Text("Choose New list to start a checklist.").foregroundStyle(Color.pencil) }
                ScrollView {
                    VStack(spacing:4) {
                        ForEach(store.book.lists) { list in
                            Button { place.list = list.id; confirmList = nil } label:{
                                HStack {
                                    Image(systemName:"list.bullet").foregroundStyle(Color.pine)
                                    Text(list.title).font(serif(16)).lineLimit(1)
                                    Spacer()
                                    Text("\(list.items.filter(\.pending).count) open").font(.system(size:12)).foregroundStyle(Color.pencil)
                                }.padding(9).background(current?.id == list.id ? Color.pine.opacity(0.1) : Color.clear,in:RoundedRectangle(cornerRadius:6))
                            }
                        }
                    }
                }
                Ridge().frame(height:110).padding(.horizontal,-21).padding(.bottom,-21)
            } else if let list = current {
                TextField("",text:Binding(get:{ list.name },set:{ value in changeList(list.id) { $0.name = value } }),prompt:Text("Name your list").foregroundColor(.pencil))
                    .font(serif(21,bold:true)).frame(height:44).accessibilityLabel("List name")
                Rule()
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(0...list.items.count,id:\.self) { i in
                            let item = i < list.items.count ? list.items[i] : Entry()
                            HStack {
                                editable(item,placeholder:"Add an item",label:"List item") { change in
                                    changeList(list.id) { draft in
                                        if i == draft.items.count { draft.items.append(Entry()) }
                                        if i < draft.items.count { change(&draft.items[i]) }
                                    }
                                }
                                if i < list.items.count {
                                    Button {
                                        changeList(list.id) { $0.items.removeAll { $0.id == item.id } }
                                    } label:{ Image(systemName:"xmark").font(.system(size:11)).frame(width:22,height:24) }
                                    .foregroundStyle(Color.pencil).accessibilityLabel("Remove item")
                                }
                            }.frame(height:36)
                            Rule()
                        }
                    }
                }.id(list.id)
                if confirmList == list.id {
                    HStack {
                        Button("Delete entire list") {
                            store.book.lists.removeAll { $0.id == list.id }
                            confirmList = nil
                            place.list = nil
                        }.foregroundStyle(Color.brick)
                        Spacer()
                        Button("Cancel") { confirmList = nil }
                    }
                } else {
                    Button { confirmList = list.id } label:{ Label("Delete list",systemImage:"trash").foregroundStyle(Color.brick) }
                }
            } else {
                Spacer()
                Image(systemName:"checklist").font(.system(size:34)).foregroundStyle(Color.pine)
                Text("A list for anything").font(serif(21,bold:true))
                Text("Keep packing lists, reading ideas and errands together here.").foregroundStyle(Color.pencil)
                Spacer()
            }
        }
    }
}
