import SwiftUI
import DockMagicKit

struct Slip:ButtonStyle {
    var tint:Color=sea
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,12).frame(minHeight:31).foregroundStyle(paper)
            .background(RoundedRectangle(cornerRadius:6).fill(tint.gradient)
                .shadow(color:ink.opacity(0.32),radius:1,y:2))
            .brightness(configuration.isPressed ? -0.1 : 0)
    }
}
extension View {
    func writing()->some View {
        self.textFieldStyle(.plain).padding(9).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(sea.opacity(0.4)))
    }
}
struct Journal:View {
    let c:PopupContext
    @ObservedObject var shelf=Shelf.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var query=""
    @State var filter:UUID?
    @State var people=false
    @State var confirm=false
    @State var picking=false
    @State var message=""
    var book:Book { c.isPreview ? (c.previewState == .empty ? Book() : Book.sample) : shelf.book }
    var state:String { c.isPreview ? status(c.previewState) : shelf.state }
    var today:Day { c.isPreview ? Day(n:c.previewExample=="A year ago" ? 20270226 : 20260910) : shelf.today }
    var page:String { picking ? "Calendar" : book.kid != nil ? "Child" : book.note != nil ? "Memory" : people ? "Children" : "Timeline" }
    func change(_ edit:(inout Book)->Void){
        var copy=book
        edit(&copy)
        shelf.save(copy)
        message=""
    }
    func start(){
        if let id=filter ?? book.children.first?.id {
            change{$0.note=First(child:id)}
        } else { change{$0.kid=Child()} }
    }
    func exportAll(){
        let data=Data(book.export.utf8)
        Task {
            do { _ = try await DM.saveFile(name:"First Times.txt",data:data); message="Book exported." }
            catch { message="File not saved. Try again or check file access." }
        }
    }
    var body:some View {
        ZStack {
            BindingCloth()
            ZStack {
                Leaf().turning(page+String(confirm),reduced)
                VStack(spacing:12) {
                    HStack(spacing:14) {
                        Tag(count:state.isEmpty ? book.entries.count : 0,lead:26).frame(width:44,height:62)
                        VStack(alignment:.leading,spacing:2){
                            Text("First Times").font(.system(size:30,weight:.bold,design:.serif))
                            Text(state.isEmpty ? page : "Memory book").foregroundStyle(rose).bold()
                        }
                        Spacer()
                        if state.isEmpty && book.kid==nil && book.note==nil && !book.children.isEmpty {
                            Button(people ? "Timeline" : "Children"){people.toggle();message=""}
                        }
                    }
                    Divider()
                    if !state.isEmpty {
                        Spacer().frame(height:60)
                        Tag(count:0,lead:84).frame(width:94,height:132)
                        Text(state).font(.title2)
                        if state.hasPrefix("Could") {
                            Text("Your saved book has been left untouched.")
                            Button("Try again"){shelf.load()}
                        }
                        Spacer()
                    } else if picking { calendar }
                    else if let k=book.kid { childForm(k) }
                    else if let e=book.note { entryForm(e) }
                    else if people { profiles }
                    else if book.entries.isEmpty {
                        Spacer().frame(height:48)
                        Tag(count:0,lead:72).frame(width:96,height:135)
                        Text("What happened today?").font(.system(size:24,weight:.semibold,design:.serif))
                        Text("A smile, a sound, a word of their own.").foregroundStyle(sea)
                        Button("Write the first memory"){start()}.buttonStyle(Slip(tint:rose))
                        Spacer()
                        if !book.children.isEmpty { Button("Export all as text"){exportAll()} }
                    } else { timeline }
                    if !message.isEmpty { Text(message).foregroundStyle(rose) }
                    if !shelf.warning.isEmpty {
                        Text(shelf.warning).foregroundStyle(rose)
                        HStack { Button("Retry"){shelf.save(book)}; Button("Export all"){exportAll()} }
                    }
                }.padding(26)
            }.padding(.leading,36).padding(.trailing,14).padding(.vertical,15)
        }.buttonStyle(Slip()).font(.system(size:14,design:.rounded)).foregroundStyle(ink).tint(sea).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
    }
    var profiles:some View {
        VStack {
            ScrollView {
                ForEach(book.children){ k in
                    HStack {
                        VStack(alignment:.leading){
                            Text(k.name).bold()
                            Text("Born "+k.born.label)
                            Text(k.born.age(today)+" today").foregroundStyle(sea)
                        }
                        Spacer()
                        Button("Edit"){change{$0.kid=k}}
                    }.padding(8)
                    Divider()
                }
            }
            Button("Add child"){change{$0.kid=Child()}}
        }
    }
    var timeline:some View {
        let items=book.timeline(filter,query)
        return VStack(spacing:12){
            HStack {
                TextField("Search memories",text:$query).writing()
                Menu {
                    Button("All children"){filter=nil}
                    ForEach(book.children){ k in Button(k.name){filter=k.id} }
                } label: {
                    Text((filter.flatMap{book.person($0)?.name} ?? "All children")).lineLimit(1).writing()
                }.menuStyle(.borderlessButton).frame(width:136)
            }
            if items.isEmpty {
                Spacer()
                Text("No matching memories.")
                Button("Show everything"){query="";filter=nil}
                Spacer()
            } else {
                ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:10){
                        ForEach(items){ e in
                            if let k=book.person(e.child) {
                                HStack(alignment:.top,spacing:8){
                                    Tag(count:e.day.n%7+1,swing:!c.isPreview && shelf.swing?.entry==e.id ? shelf.swing:nil,rest:3)
                                        .frame(width:42,height:66).offset(y:-8)
                                    VStack(alignment:.leading,spacing:4){
                                        Text(k.name+"  ·  "+e.day.label).bold().foregroundStyle(rose)
                                        Text(e.line).font(.system(size:18,weight:.medium,design:.serif)).fixedSize(horizontal:false,vertical:true)
                                        Text(k.born.age(e.day)+(e.day.n==today.n-10000 ? "  ·  A year ago" : "")).foregroundStyle(sea)
                                    }
                                    Spacer()
                                    Button("Edit"){change{$0.note=e}}
                                }.padding(.vertical,10).padding(.horizontal,15)
                                .background(Leaf(corner:13).shadow(color:ink.opacity(0.23),radius:2,y:2))
                                .id(e.id)
                            }
                        }
                    }.padding(5)
                }.onAppear {
                    if let event=shelf.swing { reader.scrollTo(event.entry,anchor:.top) }
                }
                }
            }
            HStack {
                Button("Export all as text"){exportAll()}
                Spacer()
                Button("New first"){start()}.buttonStyle(Slip(tint:rose))
            }
        }
    }
    var calendar:some View {
        let day=book.kid?.born ?? book.note?.day ?? today
        return VStack(spacing:18){
            Text(book.kid==nil ? "Date of first" : "Date of birth").font(.title2)
            DatePicker("Choose date",selection:Binding(get:{day.date ?? Date()},set:{ date in
                change{ b in
                    if b.kid != nil { b.kid?.born=Day.from(date) } else { b.note?.day=Day.from(date) }
                }
            }),in:...(today.date ?? Date()),displayedComponents:.date)
            .datePickerStyle(.graphical).labelsHidden().environment(\.calendar,Day.cal).padding().background(paper,in:RoundedRectangle(cornerRadius:12))
            Button("Done"){picking=false}
        }.frame(maxHeight:.infinity)
    }
    func actions(_ id:UUID,_ existing:Bool,_ issue:String?,_ commit:@escaping ()->Void)->some View {
        VStack(spacing:14) {
            if confirm {
                Text(book.kid==nil ? "Delete this memory?" : "Delete this child and all their memories?").bold()
                HStack {
                    Button("Keep"){confirm=false}
                    Button("Delete permanently"){
                        change{$0.remove(id)}
                        confirm=false
                        filter=nil
                        if book.children.isEmpty {people=false}
                    }.buttonStyle(Slip(tint:rose))
                }
            } else {
                if let issue { Text(issue).foregroundStyle(rose) }
                HStack {
                    Button("Cancel"){change{$0.note=nil;$0.kid=nil}}
                    if existing {Button("Delete"){confirm=true}.buttonStyle(Slip(tint:rose))}
                    Spacer()
                    Button("Save"){commit()}.disabled(issue != nil).opacity(issue==nil ? 1:0.45)
                }
            }
        }
    }
    func childForm(_ k:Child)->some View {
        let existing=book.person(k.id) != nil
        return VStack(alignment:.leading,spacing:18) {
            Text(existing ? "Edit child" : "Who is this book for?").font(.title2)
            TextField("Child’s name",text:Binding(get:{k.name},set:{ name in change{$0.kid?.name=name} })).writing()
            HStack { Text("Born"); Button(k.born.label){picking=true} }
            Text(k.born.age(today)+" today").foregroundStyle(sea)
            Spacer()
            actions(k.id,existing,book.problem(k)){
                change{ b in
                    if let i=b.children.firstIndex(where:{$0.id==k.id}) { b.children[i]=k }
                    else { b.children.append(k) }
                    b.kid=nil
                    if !people && !existing { b.note=First(child:k.id) }
                }
            }
        }
    }
    func entryForm(_ e:First)->some View {
        let existing=book.entries.contains{$0.id==e.id}
        return VStack(alignment:.leading,spacing:16) {
            Text(existing ? "Edit memory" : "A new first").font(.title2)
            TextField("What happened?",text:Binding(get:{e.line},set:{ line in change{$0.note?.line=line} }),axis:.vertical).lineLimit(2...5).writing()
            Menu {
                ForEach(book.children){ k in Button(k.name){change{$0.note?.child=k.id}} }
            } label: { Text((book.person(e.child)?.name ?? "Choose child")).lineLimit(1).writing() }.menuStyle(.borderlessButton)
            HStack { Button(e.day.label){picking=true}; Text(book.person(e.child)?.born.age(e.day) ?? "").foregroundStyle(sea) }
            Spacer()
            actions(e.id,existing,book.problem(e)){
                change{ b in
                    b.entries.removeAll{$0.id==e.id}
                    b.entries.append(e)
                    b.note=nil
                }
                shelf.didCommit(e)
                filter=nil
                query=""
            }
        }
    }
}
