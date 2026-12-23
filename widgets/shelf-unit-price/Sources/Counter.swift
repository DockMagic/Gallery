import SwiftUI
import DockMagicKit

struct Stamp: ButtonStyle {
    var color = ink
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(.system(size:12,weight:.bold)).lineLimit(1)
            .padding(.horizontal,10).frame(height:27)
            .foregroundStyle(.white).background(RoundedRectangle(cornerRadius:5).fill(color)
                .shadow(color:.black.opacity(0.22),radius:1,y:2))
            .opacity(c.isPressed ? 0.6 : 1)
    }
}
struct Counter: View {
    let c: PopupContext
    @ObservedObject var shelf = Shelf.shared
    @State private var deletion: UUID?
    var book: Book { c.isPreview ? (c.previewState == .empty ? Book() : Book.example(c.previewExample)) : shelf.book }
    var failed: Bool { c.isPreview ? c.previewState == .failed : shelf.error }
    var loading: Bool { c.isPreview ? c.previewState == .loading : !shelf.ready }
    func edit(_ action: (inout Product)->Void) {
        var b = book
        guard !b.products.isEmpty else { return }
        action(&b.products[0])
        shelf.update(b)
    }
    func field(_ hint:String,_ width:CGFloat,_ value:String,_ set:@escaping(String)->Void) -> some View {
        TextField("",text:Binding(get:{ value },set:set),prompt:Text(hint).foregroundColor(ink.opacity(0.62)))
            .accessibilityLabel(hint).textFieldStyle(.plain).font(.system(size:13,weight:.medium))
            .padding(.horizontal,6).frame(width:width,height:27)
            .background(RoundedRectangle(cornerRadius:4).fill(.white.opacity(0.78)))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink.opacity(0.32)))
    }
    func remove(_ id:UUID,_ title:String,_ action:@escaping()->Void) -> some View {
        HStack(spacing:4) {
            if deletion == id {
                Button("Delete?",action:{deletion = nil; action()}).buttonStyle(Stamp(color:redInk))
                Button("Keep"){ deletion = nil }
            } else {
                Button(title){ deletion = id }.buttonStyle(Stamp(color:redInk))
            }
        }
    }
    func pack(_ p: Product,_ i:Int) -> some View {
        let a = p.packs[i]
        let best = p.ranked.first?.id == a.id
        func change(_ action: (inout Pack)->Void) {
            edit { product in
                if let j = product.packs.firstIndex(where:{$0.id == a.id}) { action(&product.packs[j]) }
            }
        }
        func input(_ title:String,_ w:CGFloat,_ path:WritableKeyPath<Pack,String>) -> some View {
            field(title,w,a[keyPath:path]) { v in change { $0[keyPath:path] = v } }
        }
        return HStack(spacing:9) {
            VStack(alignment:.leading,spacing:4) {
                HStack(spacing:5) {
                    Text("Pack \(i+1)").bold()
                    input("Label",106,\.name)
                    Text("$").help("Price for one pack")
                    input("Price",76,\.price)
                    input("Size",74,\.quantity).help("Quantity in one pack")
                    Menu {
                        ForEach(Measure.allCases,id:\.self) { u in
                            Button(u.rawValue){ change { $0.unit = u } }
                        }
                    } label: {
                        HStack(spacing:4) { Text(a.unit.rawValue); Image(systemName:"chevron.down") }
                            .frame(width:66,height:27).background(gold,in:RoundedRectangle(cornerRadius:4))
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:65,height:27).background(gold,in:RoundedRectangle(cornerRadius:4))
                }
                HStack(spacing:5) {
                    Text("Take")
                    input("Take",42,\.take)
                    Text("pay")
                    input("Pay",42,\.pay)
                    Text("Waste")
                    input("Waste",48,\.waste)
                    Text("%")
                    input("Waste note",143,\.note)
                }
            }.frame(width:426,alignment:.leading).lineLimit(1)
            Rectangle().fill(ink.opacity(0.25)).frame(width:1,height:53)
            VStack(spacing:1) {
                Text(a.cost.map {"Deal total " + money($0)} ?? "Check deal").lineLimit(1)
                if let delta = p.change(a) { Text(delta).bold().lineLimit(1) }
                HStack {
                    if p.packs.count > 2 {
                        remove(a.id,"Remove"){ edit { $0.packs.removeAll { $0.id == a.id } } }
                    } else {
                        remove(a.id,"Clear"){ change { $0 = Pack(unit:a.unit) } }
                    }
                }
            }.font(.system(size:11,weight:.medium)).minimumScaleFactor(0.92).frame(maxWidth:.infinity)
        }.padding(.horizontal,9).frame(height:p.packs.count <= 3 ? 85 : 68)
        .background(paper,in:RoundedRectangle(cornerRadius:7))
        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(best ? gold : .clear,lineWidth:2))
    }
    func summary(_ p:Product) -> some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("I need").bold()
                field("Amount",78,p.amount){ v in edit { $0.amount = v } }
                Text(p.basis.base).bold()
                Spacer()
                if let issue = p.issue {
                    Text(issue).bold().lineLimit(2)
                } else {
                    Text(p.savings == 0 ? "Equal best price" : "Save about " + money(p.savings))
                        .font(.system(size:18,weight:.black)).lineLimit(1).minimumScaleFactor(0.6)
                    Text("vs runner-up for the same usable\namount, assuming full deals").font(.system(size:11))
                }
            }.padding(.horizontal,12).frame(height:42).background(gold.gradient)
            PriceStrip(product:p,preview:c.isPreview).id(p.id)
        }
    }
    func editor(_ p:Product) -> some View {
        VStack(spacing:6) {
            HStack {
                field("Product name",185,p.name){ v in edit { $0.name = v } }
                Spacer()
                Button("Add pack"){
                    edit { if $0.packs.count < 5 { $0.packs.append(Pack(unit:$0.basis)) } }
                }.disabled(p.packs.count >= 5).opacity(p.packs.count >= 5 ? 0.45 : 1)
                remove(p.id,"Delete product"){
                    var b = book
                    b.products.removeAll { $0.id == p.id }
                    shelf.update(b)
                }
            }.padding(.horizontal,10).frame(height:43).background(paper,in:RoundedRectangle(cornerRadius:6))
            summary(p)
            ScrollView {
                VStack(spacing:5) {
                    ForEach(Array(p.packs.enumerated()),id:\.element.id) { i,_ in pack(p,i) }
                }.padding(.trailing,8)
            }.id(p.id)
            HStack {
                VStack(alignment:.leading,spacing:2) {
                    Text(p.title.isEmpty ? "Name this product to record prices." : "Baseline • " + p.stamp).bold()
                    Text("Edits save automatically. Record to replace the baseline.")
                }
                Spacer()
                Button("Record prices"){ edit { $0.record(at:Date()) } }
                    .disabled(p.issue != nil || p.title.isEmpty).opacity(p.issue != nil || p.title.isEmpty ? 0.45 : 1)
            }.padding(7).background(paper,in:RoundedRectangle(cornerRadius:6))
        }
    }
    func add() {
        var b = book
        b.products.insert(Product(),at:0)
        deletion = nil
        shelf.update(b)
    }
    var body: some View {
        VStack(spacing:8) {
            HStack(spacing:10) {
                Text("Shelf Ticket").font(.system(size:24,weight:.black)).foregroundStyle(paper)
                Spacer()
                if !loading && !book.products.isEmpty {
                    Menu {
                        ForEach(Array(book.products.enumerated()),id:\.element.id) { i,p in
                            Button(p.title.isEmpty ? "Untitled • \(i+1)" : p.title){
                                var b = book
                                if let j = b.products.firstIndex(where:{$0.id == p.id}) {
                                    let selected = b.products.remove(at:j)
                                    b.products.insert(selected,at:0)
                                    deletion = nil
                                    shelf.update(b)
                                }
                            }
                        }
                    } label: {
                        Text("Products (\(book.products.count)) ▾").bold().padding(7).background(paper,in:RoundedRectangle(cornerRadius:5))
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).frame(width:115,height:27).background(paper,in:RoundedRectangle(cornerRadius:5))
                    Button("New product",action:add).buttonStyle(Stamp(color:redInk))
                }
            }
            if failed && !loading {
                HStack {
                    Text("Changes unsaved. If storage is full, shorten notes or remove unused products.")
                    Button("Retry"){ shelf.update(book) }
                }.foregroundStyle(paper)
            }
            if !loading, let p = book.products.first { editor(p) }
            else {
                VStack(spacing:0) {
                    Rail().frame(height:8)
                    Text(failed ? "Storage unavailable" : loading ? "Reading saved products" : "Which pack costs less?")
                        .font(.system(size:25,weight:.black)).foregroundStyle(.white)
                        .frame(maxWidth:.infinity).frame(height:76).background(redInk)
                    Spacer()
                    Bars().frame(width:220,height:66)
                    Text(failed ? "Saved prices are protected. Try reading them again." : loading ? "Checking your shelf…" : "Compare two to five packs").font(.system(size:20,weight:.bold)).padding()
                    if failed { Button("Retry"){ Task { await shelf.load() } } }
                    else if !loading {
                        Text("Enter a single pack price and size. For 3 for 2, take 3 and pay 2.\nAllow for waste to see what you pay for the amount you use.")
                            .multilineTextAlignment(.center).font(.system(size:14)).lineSpacing(4)
                        Button("Add first product",action:add).padding(.top,24)
                    }
                    Spacer()
                    Rail().frame(height:8)
                }.background(gold.gradient).clipShape(RoundedRectangle(cornerRadius:9))
            }
        }.font(.system(size:12,weight:.medium)).monospacedDigit().buttonStyle(Stamp())
        .foregroundStyle(ink).padding(16).frame(width:c.size.width,height:c.size.height)
        .background(ink.gradient).environment(\.colorScheme,.light)
        .task { if !c.isPreview { await shelf.load() } }

    }
}
