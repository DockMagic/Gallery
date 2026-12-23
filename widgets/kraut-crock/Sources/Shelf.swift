import SwiftUI
import DockMagicKit

struct Tag:ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(hand(14)).padding(.horizontal,11).frame(minHeight:31)
            .foregroundStyle(primary ? ink:chalk)
            .background(primary ? honey:mint.opacity(0.11),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(chalk.opacity(0.22)))
            .opacity(configuration.isPressed ? 0.5:1)
    }
}
struct Shelf:View {
    @ObservedObject var store:Pantry
    @State var cellar = false
    @State var creating = false
    @State var selected:UUID?
    @State var confirmDiscard = false
    @State var days = 1
    init(c:PopupContext) {
        let p = c.isPreview ? Pantry(c):Pantry.shared
        store = p
        _creating = State(initialValue:c.previewExample == "New batch")
        _cellar = State(initialValue:c.previewExample == "Cellar")
        _selected = State(initialValue:c.previewExample == "Open jar" ? p.book.active.first?.id:nil)
    }
    var draft:Recipe {store.book.draft ?? Recipe()}
    func field(_ title:String,_ path:WritableKeyPath<Recipe,String>)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).foregroundStyle(mint)
            TextField("",text:Binding(get:{draft[keyPath:path]},set:{s in var r = draft; r[keyPath:path] = s; store.book.draft = r}))
                .textFieldStyle(.plain).padding(8).background(.black.opacity(0.21),in:RoundedRectangle(cornerRadius:7))
                .overlay(alignment:.bottom){Rectangle().fill(mint.opacity(0.5)).frame(height:1)}
        }
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Text("Kraut Crock").font(hand(24))
                Spacer()
                if creating || selected != nil {
                    Button("Back"){creating = false; selected = nil; confirmDiscard = false}
                } else if store.ready {
                    Button(cellar ? "Active":"Cellar"){cellar.toggle()}
                    Button(store.book.draft == nil ? "New batch":"Resume draft"){creating = true}.buttonStyle(Tag(primary:true))
                }
            }
            if store.unsaved {
                HStack {Text("Unsaved. Check space or shorten your text."); Button("Retry"){store.save()}}.foregroundStyle(honey)
            }
            if !store.warning.isEmpty {Text(store.warning).foregroundStyle(honey)}
            ScrollView {
                if !store.ready {
                    empty(store.failed ? "Couldn’t read the shelf":"Reading the shelf")
                    if store.failed {Button("Retry"){store.load()}}
                    supplies.padding(.top,20)
                } else if creating { form }
                else if let j = store.book.jars.first(where:{$0.id == selected}) { detail(j) }
                else { list }
            }.id(creating ? "draft":selected?.uuidString ?? String(cellar))
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .font(.system(size:13,weight:.medium,design:.rounded)).foregroundStyle(chalk).tint(honey).buttonStyle(Tag())
            .background(Wall())
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in store.objectWillChange.send()}
    }
    func empty(_ message:String)->some View {
        VStack(spacing:12) {
            Crock(label:"Kraut",blue:true).frame(width:152,height:146)
            Plank().padding(.top,-18).zIndex(-1)
            Text(message).font(hand(20))
        }.padding(.top,24)
    }
    var supplies:some View {
        VStack(spacing:-6) {
            StillLife().zIndex(1)
            Plank()
        }
    }
    @ViewBuilder var list:some View {
        let jars = cellar ? store.book.jars.filter{$0.end != nil}.reversed().map{$0}:store.book.active
        if jars.isEmpty {
            VStack(spacing:12) {
            empty(cellar ? "The cellar is empty":"Your shelf is ready")
            Text(cellar ? "Finished batches and their recipes will appear here.":"Choose dry salting or brine to start a batch.").foregroundStyle(mint)
            supplies.padding(.top,19)
            }
        } else {
            VStack(spacing:14) {
                Text(cellar ? "Cellar · finished batches":"Active jars · oldest first").foregroundStyle(mint).frame(maxWidth:.infinity,alignment:.leading)
                ForEach(jars){ j in
                    VStack(spacing:0) {
                        Button {
                            selected = j.id
                            days = 1
                        } label:{
                            HStack(spacing:16) {
                                Crock(label:"Day \(j.day(Date()))",blue:j.recipe.brine).frame(width:154,height:150)
                                VStack(alignment:.leading,spacing:6) {
                                    Text(j.recipe.name).font(hand(19)).lineLimit(2)
                                    Text(j.recipe.mode+" · "+j.recipe.percent+"%").foregroundStyle(mint).lineLimit(1)
                                    if let end = j.end {Text("Finished "+stamp(end))}
                                    else {
                                        Text(j.taste.map{"Taste "+stamp($0)} ?? "Taste unset").foregroundStyle(honey)
                                        if let p = j.press {Text("Press down "+stamp(p))}
                                    }
                                }
                                Spacer()
                                Image(systemName:"chevron.right").foregroundStyle(mint)
                            }.padding(.horizontal,10).contentShape(Rectangle())
                        }.buttonStyle(.plain).zIndex(1)
                        Plank().padding(.top,-6)
                    }
                }
                if jars.count == 1 { supplies.padding(.top,90) }
            }
        }
    }
    var form:some View {
        VStack(alignment:.leading,spacing:11) {
            HStack {
                ForEach([false,true],id:\.self){ b in
                    Button(b ? "Brine":"Dry salting"){
                        var d = draft; d.brine = b; store.book.draft = d
                    }.buttonStyle(Tag(primary:draft.brine == b))
                }
                Spacer()
                Crock(label:draft.salt.map(grams) ?? "Salt",blue:draft.brine).frame(width:90,height:78)
            }
            field("Jar name",\.name)
            HStack {
                field(draft.base+" (g)",\.weight)
                field("Salt (%)",\.percent)
                field("Room (°C)",\.temperature)
            }
            Text(draft.salt.map{"Salt to weigh · "+grams($0)} ?? "Enter grams up to 1,000,000 and 0.01–100% salt (at least 0.005 g).").foregroundStyle(honey)
            field("Ingredients & recipe (optional)",\.ingredients)
            if !clean(draft.temperature).isEmpty && !(-100...100).contains(number(draft.temperature) ?? 101) { Text("Room temperature must be −100 to 100 °C.") }
            if store.book.draft != nil {
                HStack {
                    Button(confirmDiscard ? "Confirm discard":"Discard draft"){
                        if confirmDiscard {store.book.draft = nil; confirmDiscard = false; creating = false}
                        else {confirmDiscard = true}
                    }
                    if confirmDiscard {Button("Keep"){confirmDiscard = false}}
                }
            }
            HStack(spacing:12) {
                Button("Start today") {
                    guard draft.valid else {return}
                    var r = draft; r.name = clean(r.name)
                    let jar = Jar(recipe:r)
                    var next = store.book; next.jars.append(jar); next.draft = nil; store.book = next
                    creating = false; cellar = false; selected = jar.id; days = 1
                }.buttonStyle(Tag(primary:true)).disabled(!draft.valid).opacity(draft.valid ? 1:0.5)
                Text("You can set reminders next.").foregroundStyle(mint)
            }
        }.padding(3)
    }
    func detail(_ j:Jar)->some View {
        let r = j.recipe
        return VStack(alignment:.leading,spacing:6) {
            HStack(alignment:.bottom,spacing:10) {
                Crock(label:"Day \(j.day(Date()))",blue:r.brine,opened:true,preview:store.preview).frame(width:154,height:149).padding(.leading,36)
                VStack(alignment:.leading,spacing:4) {
                    Text(r.name).font(hand(19))
                    Text(r.mode+" · Started "+stamp(j.start)).foregroundStyle(mint)
                    Text(r.base+" "+r.weight+" g · "+r.percent+"% salt")
                    Text("Salt "+(r.salt.map(grams) ?? "unknown")+(r.temperature.isEmpty ? "":" · "+r.temperature+" °C")).foregroundStyle(honey)
                    if !r.ingredients.isEmpty {Text(r.ingredients).foregroundStyle(chalk.opacity(0.87))}
                }.frame(maxWidth:.infinity,minHeight:149,alignment:.leading).padding(.bottom,2)
            }.padding(.top,18)
            Plank().padding(.top,-12).zIndex(-1)
            if j.end == nil {
                HStack {
                    Text("Reminders").font(hand(16)).foregroundStyle(mint)
                    Text("In \(days) day\(days == 1 ? "":"s") at 10 AM")
                    Spacer()
                    Button("−"){days = max(1,days-1)}.disabled(days == 1)
                    Button("+"){days = min(29,days+1)}.disabled(days == 29)
                }
                reminder(j,true)
                reminder(j,false)
            }
            Text("Tasting notes").font(hand(16)).foregroundStyle(mint)
            TextField("Aroma, crunch, tang…",text:Binding(get:{store.book.jars.first(where:{$0.id == j.id})?.notes ?? ""},set:{s in
                if let i = store.book.jars.firstIndex(where:{$0.id == j.id}) {store.book.jars[i].notes = s}
            }),axis:.vertical).lineLimit(2...).textFieldStyle(.plain).padding(9).background(.black.opacity(0.21),in:RoundedRectangle(cornerRadius:8))
            if j.end == nil {
                Button("Finish & move to cellar"){store.change(j,press:false,days:nil,finish:true)}.disabled(store.busy)
            } else if store.book.draft == nil {
                Button("Repeat recipe"){store.book.draft = r; creating = true; selected = nil}.buttonStyle(Tag(primary:true))
            } else {
                Text("Start or discard your current draft before repeating this recipe.")
            }
        }.padding(3)
    }
    func reminder(_ j:Jar,_ press:Bool)->some View {
        let date = press ? j.press:j.taste
        return HStack {
            Text(press ? "Press down":"Taste")
            Text(date.map(stamp) ?? "Off").foregroundStyle(honey)
            Spacer()
            Button(date == nil ? "Set":"Reset"){store.change(j,press:press,days:days)}
            if date != nil {Button("Clear"){store.change(j,press:press,days:nil)}}
        }.disabled(store.busy)
    }
}
