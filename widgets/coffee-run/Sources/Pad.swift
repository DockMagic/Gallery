import DockMagicKit
import SwiftUI

struct Pad:View {
    let c:PopupContext
    @ObservedObject var model = Ledger.shared
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var feedback = ""
    @State private var removing = false
    var run:Run { c.isPreview ? (c.previewState == .empty ? Run() : Run.example) : model.run }
    var amber:Color { t.hue(.amber,.text) }
    var body:some View {
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let ready = c.isPreview ? !error && c.previewState != .loading : model.ready
        VStack(spacing:12) {
            HStack {
                Cup().frame(width:38,height:38)
                Text("Coffee Run").font(DMDesign.popupTitle)
                Spacer()
                if ready, let p = run.next { Text("Next up  ·  \(p.name)").bold().foregroundStyle(amber) }
            }
            if error {
                HStack {
                    Text(ready ? "Changes unsaved. Retry before closing." : "Can’t read the saved team. Your data is untouched.")
                    Button("Retry") { if ready { model.save() } else { Task { await model.load() } } }
                }.foregroundStyle(t.warning)
            }
            if !ready {
                Spacer()
                Cup().frame(height:80)
                Text(error ? "Order pad unavailable" : "Opening the order pad")
                Spacer()
            } else if let draft = run.draft {
                editor(draft)
            } else {
                HStack(spacing:16) {
                    roster.frame(width:216)
                    pad
                }.clipped()
            }
        }.font(DMDesign.popupBody).foregroundStyle(t.primaryText).padding(16)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(t.surface)
    }
    var roster:some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Who’s in?").font(.headline)
                Spacer()
                Button("Add person") { model.run.draft = Draft() }.disabled(run.people.count >= 80)
            }
            if run.people.isEmpty {
                Spacer()
                Text("Start your team").bold()
                Text("Add a colleague and their usual coffee. Tap their name to order.").foregroundStyle(t.secondaryText).fixedSize(horizontal:false,vertical:true)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing:6) {
                        ForEach(run.people) { p in
                            HStack(spacing:4) {
                                Button {
                                    feedback = ""
                                    withAnimation(reduced ? nil : .easeOut(duration:0.36)) { model.run.toggle(p.id) }
                                } label:{
                                    HStack {
                                        Image(systemName:p.today == nil ? "circle" : "checkmark.circle.fill").foregroundStyle(p.today == nil ? t.secondaryText : amber)
                                        VStack(alignment:.leading,spacing:3) {
                                            HStack { Text(p.name).bold().fixedSize(horizontal:false,vertical:true); Spacer(); Text("\(p.turns) " + (p.turns == 1 ? "run" : "runs")).font(.system(size:11)).foregroundStyle(t.secondaryText) }
                                            Text((p.today ?? p.usual).kind).font(.system(size:12)).foregroundStyle(t.secondaryText)
                                        }
                                    }.padding(.vertical,7).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                Button { model.run.draft = Draft(editing:p.id,name:p.name,drink:p.usual) } label:{
                                    Image(systemName:"pencil").frame(width:24,height:26)
                                }.buttonStyle(.plain).help("Edit usual or remove person")
                            }.padding(.horizontal,8).background(p.today == nil ? t.raised : t.hue(.amber,.tint),in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }
                Text("Fewest runs goes next.").font(.caption).foregroundStyle(t.secondaryText)
            }
        }
    }
    @FocusState private var priceFocus:[String]?
    var pad:some View {
        VStack(spacing:0) {
            HStack {
                Text("CAFÉ ORDER").tracking(2).bold()
                Spacer()
                let count = run.shares.count
                Text("\(count) " + (count == 1 ? "cup" : "cups")).bold()
            }.foregroundStyle(rust).padding(.horizontal,18).frame(height:38)
            .background(paper)
            Canvas { ctx,size in
                var line = Path()
                line.move(to:CGPoint(x:0,y:1))
                line.addLine(to:CGPoint(x:size.width,y:1))
                ctx.stroke(line,with:.color(ink.opacity(0.65)),style:StrokeStyle(lineWidth:2,dash:[5,4]))
            }.frame(height:2).background(paper)
            ticket(run).id(run.finished)
                .transition(reduced ? .identity : .asymmetric(insertion:.opacity.animation(.easeIn(duration:0.15).delay(0.38)),removal:.modifier(active:Tear(progress:1),identity:Tear(progress:0))))
                .clipped()
            if !run.groups.isEmpty {
                HStack {
                    Picker("Fetched by",selection:Binding(get:{run.fetcher?.id},set:{model.run.runner = $0})) {
                        ForEach(run.people) { p in Text(p.name).tag(Optional(p.id)) }
                    }.lineLimit(1)
                }.padding(.top,10)
                HStack {
                    Button(feedback.isEmpty ? "Copy order" : feedback) {
                        let order = run.order
                        Task { do { try await DM.copy(order); feedback = "Copied" } catch { feedback = "Retry copy" } }
                    }
                    Spacer()
                    Button("Finish run") {
                        feedback = ""
                        priceFocus = nil
                        withAnimation(reduced ? nil : .linear(duration:0.55)) { model.run.finish(at:Date()) }
                    }.buttonStyle(.borderedProminent).tint(t.accent).disabled(model.failed || (run.fetcher?.turns ?? 0) >= 999999999)
                }.padding(.top,8)
            }
        }
    }
    func ticket(_ sheet:Run) -> some View {
        VStack(spacing:6) {
            if sheet.groups.isEmpty {
                Spacer()
                Cup().frame(height:62)
                Text(sheet.finished == nil ? "A fresh ticket" : "Run finished").font(.custom("Noteworthy-Bold",size:21))
                Text("Tap names to add drinks here.")
                Spacer()
            } else {
                Text("Tap a name here to change just this run.").font(.system(size:12)).foregroundStyle(rust)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment:.leading,spacing:6) {
                            ForEach(sheet.groups) { g in
                                group(g).id(g.id)
                            }
                            HStack {
                                Text("Total").bold()
                                Spacer()
                                Text(sheet.total.map(money) ?? "Enter all prices").bold()
                            }.font(.system(size:17,design:.serif)).padding(.vertical,3)
                            Rule()
                            ForEach(sheet.shares,id:\.name) { share in
                                HStack {
                                    todayButton(share.name)
                                    Spacer()
                                    Text(share.amount.map(money) ?? "Unpriced").monospacedDigit()
                                }
                            }
                        }.padding(.horizontal,3)
                    }.onChange(of:sheet.people) { old,new in
                        for person in new {
                            let previous = old.first { $0.id == person.id }
                            if let d = person.today, previous?.today != d { proxy.scrollTo(d.key); break }
                        }
                    }
                }
            }
        }.padding(.horizontal,14).padding(.top,8).padding(.bottom,14)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(ink).environment(\.colorScheme,.light)
        .background(paper,in:Ticket())
    }
    func group(_ g:DrinkGroup) -> some View {
        VStack(alignment:.leading,spacing:3) {
            VStack(alignment:.leading,spacing:0) {
                Text("\(g.names.count) × \(g.drink.size) \(g.drink.kind)").font(.custom("Noteworthy-Bold",size:18))
                Rule()
                Text(g.drink.details).font(.custom("Noteworthy-Light",size:15))
                Rule()
                LazyVGrid(columns:[GridItem(.adaptive(minimum:85),spacing:4,alignment:.leading)],alignment:.leading,spacing:2) {
                    ForEach(g.names,id:\.self) { name in todayButton(name) }
                }
                Rule()
            }.modifier(WriteOrder(reduced:reduced || c.isPreview)).id(g.names)
            HStack {
                Text("Each")
                TextField("Price",text:Binding(get:{
                    if priceFocus != g.id, let amount = g.share { return money(amount) }
                    return g.price
                },set:{model.run.price(g.id,$0)})).focused($priceFocus,equals:g.id)
                .textFieldStyle(.plain).padding(.horizontal,5).frame(width:125,height:21)
                .background(ink.opacity(0.07),in:RoundedRectangle(cornerRadius:4))
                .onSubmit { priceFocus = nil }
                Spacer()
                if let n = g.share { Text(money(n*g.names.count)).monospacedDigit() }
                else if !g.price.isEmpty { Text("Check price").foregroundStyle(rust) }
            }.font(.system(size:12))
        }
    }
    func todayButton(_ name:String) -> some View {
        Button {
            if let p = run.people.first(where:{$0.name == name}) { model.run.draft = Draft(editing:p.id,once:true,name:name,drink:p.today ?? p.usual) }
        } label:{
            Text(name).font(.custom("Noteworthy-Bold",size:14)).foregroundStyle(rust).frame(minHeight:21).contentShape(Rectangle())
        }.buttonStyle(.plain).help("Change for this run only")
    }
    func field(_ label:String,_ key:WritableKeyPath<Draft,String>,_ d:Draft) -> some View {
        LabeledContent(label) {
            TextField(label,text:Binding(get:{model.run.draft?[keyPath:key] ?? d[keyPath:key]},set:{ s in
                var v = String(s.prefix(40))
                while v.utf8.count > 120 { v.removeLast() }
                model.run.draft?[keyPath:key] = v
            })).frame(width:300)
        }
    }
    func editor(_ d:Draft) -> some View {
        VStack(alignment:.leading,spacing:14) {
            Text(d.once ? "\(d.name) · This run only" : d.editing == nil ? "Add a colleague" : "Edit usual · Future orders").font(.headline).foregroundStyle(amber)
            if !d.once { field("Name",\.name,d) }
            field("Drink",\.drink.kind,d)
            field("Size",\.drink.size,d)
            field("Milk",\.drink.milk,d)
            Stepper("Sugar · \(d.drink.sugar)",value:Binding(get:{d.drink.sugar},set:{model.run.draft?.drink.sugar = $0}),in:0...20)
            Text(run.issue(d) ?? "Use “None” for no milk.").font(.caption).foregroundStyle(t.secondaryText)
            HStack {
                if !d.once, let id = d.editing {
                    Button(removing ? "Confirm removal" : "Remove") {
                        if removing {
                            model.run.people.removeAll{$0.id == id}
                            model.run.draft = nil
                            removing = false
                            feedback = ""
                        } else { removing = true }
                    }.foregroundStyle(t.critical)
                }
                Spacer()
                Button("Cancel") { model.run.draft = nil; removing = false }
                Button(d.once ? "Apply today" : "Save usual") { model.run.apply(); removing = false; feedback = "" }.disabled(run.issue(d) != nil).buttonStyle(.borderedProminent)
            }
        }.padding(20).background(t.raised,in:RoundedRectangle(cornerRadius:12))
    }
}

struct WriteOrder:ViewModifier {
    let reduced:Bool
    @State private var written = false
    func body(content:Content) -> some View {
        content.modifier(Ink(amount:written || reduced ? 1 : 0))
            .onAppear {
                withAnimation(reduced ? nil : .easeInOut(duration:0.46)) { written = true }
            }
    }
}
