import SwiftUI

struct Editor:View {
    @ObservedObject var model:Ledger
    let draft:Entry
    var calendar:Bool
    @State private var picking = ""
    @State private var showError = false
    func field(_ path:WritableKeyPath<Entry,String>) -> Binding<String> {
        Binding(get:{draft[keyPath:path]},set:{ s in
            var entry = model.book.draft ?? draft
            if s.count <= 128 { entry[keyPath:path] = s }
            else { entry[keyPath:path] = "Amount too long" }
            model.edit(entry)
        })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {
                Text(draft.id == nil ? "New invoice":draft.paid == nil ? "Edit invoice":"Record payment").font(.roman(23))
                Spacer()
                Rosette().frame(width:37,height:37)
            }
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:5) {
                    Text("Invoice amount").fontWeight(.medium)
                    amount("Amount",field(\.amount))
                }
                choice("Invoice currency",draft.foreign)
                Button { var d = draft; swap(&d.home,&d.foreign); model.edit(d) } label:{
                    Image(systemName:"arrow.left.arrow.right")
                }.buttonStyle(BookButton()).help("Swap invoice and home currencies").accessibilityLabel("Swap currencies").padding(.top,19)
                choice("Home currency",draft.home)
            }
            HStack {
                choice("Issue date",Day.label(draft.issued))
                if let paid = draft.paid { choice("Payment date",Day.label(paid)) }
            }
            Perforation().stroke(Color.faded,style:StrokeStyle(lineWidth:1,dash:[3,3])).frame(height:1)
            if draft.paid != nil {
                Text("Amount received in \(draft.home)  ·  Optional").fontWeight(.medium)
                amount("Use the payment date’s rate",field(\.bank))
                Text("The amount your bank credited replaces the reference value.").foregroundStyle(Color.faded)
            } else {
                Text("The difference is tracked in \(draft.home).").font(.roman(16))
                Text("Weekends and holidays use the last published rate. You can record the payment date or bank amount later.").lineSpacing(4).foregroundStyle(Color.faded).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
            if showError, let error = draft.issue {
                Text(error).foregroundStyle(Color.rust).fontWeight(.medium).fixedSize(horizontal:false,vertical:true)
            }
            HStack {
                Button("Cancel") { model.edit(nil) }.buttonStyle(BookButton(fill:.vellum,text:.ink))
                Spacer()
                Button(draft.paid != nil ? "Save payment":draft.id == nil ? "Add invoice":"Save open invoice") {
                    showError = true
                    if draft.issue == nil { model.commit() }
                }.buttonStyle(BookButton(fill:.pine)).keyboardShortcut(.defaultAction)
            }
        }.padding(30).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(SecurityPaper()).clipShape(RoundedRectangle(cornerRadius:7))
        .overlay {
            if !picking.isEmpty || calendar {
                let kind = calendar ? "Issue date":picking
                ZStack {
                    Color.binding.opacity(0.6).onTapGesture { picking = "" }
                    VStack(spacing:13) {
                        HStack {
                            Text(kind).font(.roman(18))
                            Spacer()
                            Button("Back") { picking = "" }.buttonStyle(BookButton())
                        }
                        if kind.hasSuffix("date") {
                            DateSheet(selected:kind == "Issue date" ? draft.issued:draft.paid ?? model.today,
                                      earliest:kind == "Issue date" ? Day.first:draft.issued,
                                      latest:kind == "Issue date" ? draft.paid ?? model.today:model.today) { s in
                                var d = draft
                                if kind == "Issue date" { d.issued = s } else { d.paid = s }
                                model.edit(d)
                                picking = ""
                            }
                        } else {
                            ScrollView {
                                LazyVStack(spacing:0) {
                                    ForEach(Money.codes,id:\.self) { code in
                                        Button {
                                            var d = draft
                                            if kind == "Home currency" { d.home = code } else { d.foreign = code }
                                            model.edit(d)
                                            picking = ""
                                        } label:{
                                            HStack {
                                                Text(code).font(.serial(14))
                                                Text(Locale(identifier:"en_US").localizedString(forCurrencyCode:code) ?? code)
                                                Spacer()
                                                if code == (kind == "Home currency" ? draft.home:draft.foreign) { Image(systemName:"checkmark") }
                                            }.padding(8).contentShape(Rectangle())
                                                .overlay(alignment:.bottom) { Rectangle().fill(Color.pine.opacity(0.25)).frame(height:1) }
                                        }.buttonStyle(.plain)
                                    }
                                }
                            }.frame(height:300)
                        }
                    }.padding(25).frame(width:400).background(SecurityPaper()).clipShape(RoundedRectangle(cornerRadius:8))
                }
            }
        }
    }
    func amount(_ hint:String,_ binding:Binding<String>) -> some View {
        TextField(hint,text:binding).textFieldStyle(.plain).font(.system(size:15,weight:.medium)).monospacedDigit()
            .padding(.horizontal,8).frame(height:35)
            .background(Color.vellum.opacity(0.9)).overlay(alignment:.bottom){Rectangle().fill(Color.pine).frame(height:1.6)}
    }
    func choice(_ label:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Text(label).fontWeight(.medium).fixedSize()
            Button { picking = label } label:{
                HStack {
                    Text(value).font(.serial(14))
                    Spacer()
                    Image(systemName:label.hasSuffix("date") ? "calendar":"chevron.down")
                }.padding(.horizontal,10).frame(height:35)
                    .background(Color.vellum).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color.pine.opacity(0.55)))
            }.buttonStyle(.plain)
        }.frame(minWidth:label.hasSuffix("date") ? 160:109)
    }
}
struct DateSheet:View {
    let selected:String
    let earliest:String
    let latest:String
    let pick:(String)->Void
    @State private var page:String
    init(selected:String,earliest:String,latest:String,pick:@escaping(String)->Void) {
        self.selected = selected
        self.earliest = earliest
        self.latest = latest
        self.pick = pick
        _page = State(initialValue:String(selected.prefix(7))+"-01")
    }
    var body:some View {
        VStack(spacing:9) {
            HStack {
                arrow(-12)
                arrow(-1)
                Spacer()
                Text(Day.label(page,"MMMM yyyy")).font(.roman(16))
                Spacer()
                arrow(1)
                arrow(12)
            }
            let first = Day.date(page) ?? Date()
            let off = (Day.cal.component(.weekday,from:first)+5)%7
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:3) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { Text($0).font(.serial(12)).foregroundStyle(Color.faded) }
                ForEach(0..<42,id:\.self) { i in
                    let key = Day.add(page,i-off)
                    let valid = key >= earliest && key <= latest
                    let here = key.prefix(7) == page.prefix(7)
                    Button { pick(key) } label:{
                        Text(String(Int(key.suffix(2)) ?? 1)).font(.system(size:14,weight:.medium)).monospacedDigit()
                            .frame(width:36,height:29)
                            .foregroundStyle(key == selected ? Color.vellum:Color.ink)
                            .background(key == selected ? Color.pine:.clear,in:RoundedRectangle(cornerRadius:4))
                            .opacity(valid && here ? 1:0.27).contentShape(Rectangle())
                    }.buttonStyle(.plain).disabled(!valid).accessibilityLabel(Day.label(key))
                }
            }
            if latest == Day.today { Button("Today"){pick(latest)}.buttonStyle(BookButton(fill:.pine)) }
        }
    }
    func arrow(_ n:Int) -> some View {
        let next = Day.add(page,n,.month)
        let disabled = next.prefix(7) > latest.prefix(7) || next.prefix(7) < earliest.prefix(7)
        return Button { page = next } label:{
            Image(systemName:"chevron." + (abs(n) == 12 ? "compact.":"") + (n < 0 ? "left":"right"))
                .frame(width:24,height:28).contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(disabled).opacity(disabled ? 0.22:1)
            .accessibilityLabel((n < 0 ? "Previous ":"Next ") + (abs(n) == 12 ? "year":"month"))
    }
}
