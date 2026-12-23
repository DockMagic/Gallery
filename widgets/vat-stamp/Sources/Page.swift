import SwiftUI
import DockMagicKit

struct Press:ButtonStyle {
    var solid=false
    func makeBody(configuration c:Configuration)->some View {
        c.label.font(.system(size:12,weight:.bold)).padding(.horizontal,9).frame(height:29)
            .foregroundStyle(solid ? paper : navy)
            .background(RoundedRectangle(cornerRadius:6).fill(solid ? navy : paper.opacity(0.82))
                .shadow(color:navy.opacity(0.35),radius:0,y:c.isPressed ? 0 : 2))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(navy.opacity(0.5)))
            .opacity(c.isPressed ? 0.65 : 1)
    }
}
struct Page:View {
    let c:PopupContext
    @ObservedObject var b=Book.shared
    @State private var choosing=false
    @State private var history=false
    @State private var deleting:Stamp?
    @State private var hint=""
    @State private var saving=false
    var busy:Bool {b.pending != nil || !b.ready || saving}
    var d:Display {Display(c.isPreview,c.previewState,c.previewExample,b)}
    var body:some View {
        let ledger=Ledger(entries:d.entries)
        VStack(spacing:12){
            HStack {
                Text("VAT Stamp").font(.system(size:25,weight:.black,design:.serif))
                Spacer()
                Button("Save CSV"){b.export()}.disabled(ledger.entries.isEmpty).opacity(ledger.entries.isEmpty ? 0.45 : 1)
            }
            HStack(spacing:7){
                Button {choosing.toggle()} label:{
                    HStack {
                        Text(countries.first{$0.hasPrefix(b.draft.country+" ")} ?? "Country")
                        Spacer()
                        Image(systemName:"chevron.down")
                    }.frame(width:130)
                }
                TextField("",text:Binding(get:{b.draft.number},set:{v in
                    var a=b.draft
                    a.number=v
                    b.update(a)
                    hint=""
                }))
                .overlay(alignment:.leading){if b.draft.number.isEmpty {Text("VAT number").foregroundStyle(navy.opacity(0.68)).allowsHitTesting(false)}}
                .textFieldStyle(.plain).font(.system(size:14,weight:.bold,design:.monospaced))
                .padding(.horizontal,8).frame(height:31).background(paper,in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(navy.opacity(0.45)))
                .onSubmit{submit()}
                Button(b.draft.editing == nil ? "Check" : "Update"){submit()}.buttonStyle(Press(solid:true))
            }.disabled(busy || b.unsaved)
            if b.draft.editing != nil {
                HStack {
                    Text("Update checks a new number and keeps earlier stamps.")
                    Spacer()
                    Button("Cancel"){b.update(Draft());hint=""}.disabled(busy)
                }
            }
            if !hint.isEmpty {Text(hint).foregroundStyle(Mark.invalid.ink)}
            if !b.warning.isEmpty {
                HStack {
                    Text(b.warning)
                    if b.unsaved || !b.ready {
                        Button("Retry"){saving=true;Task{if b.ready {await b.save()} else {await b.load()};saving=false}}.disabled(saving)
                    }
                }
            }
            Impression(d:d,popup:true,strikeID:c.isPreview ? nil : b.lastStrike).frame(width:304,height:85).padding(.vertical,32)
            Group {
                if d.mark == .empty {Text("Choose the issuing country and enter a VAT number.\nEach VIES reply gets a dated stamp.")}
                else if d.mark == .checking {Text(d.vat.isEmpty ? "Opening the ledger…" : "Waiting for VIES to check "+d.vat)}
                else if let e=d.entries.first {
                    ScrollView {
                        VStack(spacing:3){
                            Text(e.name ?? e.reason ?? (e.mark == .valid ? "Registered name not supplied" : "VIES returned an invalid result.")).font(.system(size:15,weight:.bold,design:.serif))
                            if e.mark == .valid {Text(e.address ?? "Address not supplied")}
                        }.frame(maxWidth:.infinity).textSelection(.enabled)
                    }
                }
            }.multilineTextAlignment(.center).frame(height:49)
            HStack {
                Button("Clients · \(ledger.clients.count)"){history=false}.buttonStyle(Press(solid:!history))
                Button("History · \(ledger.entries.count)"){history=true}.buttonStyle(Press(solid:history))
                Spacer()
                Text("LOCAL TIME").font(.system(size:11,weight:.bold,design:.monospaced))
            }
            if ledger.entries.isEmpty {
                VStack(spacing:10){
                    Text("Client ledger").font(.system(size:20,weight:.bold,design:.serif))
                    Text("Your first check will appear here.\nRecheck a client to add to their history.").multilineTextAlignment(.center)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(RoundedRectangle(cornerRadius:10).strokeBorder(navy.opacity(0.36),style:StrokeStyle(lineWidth:1.5,dash:[5,4])))
            } else {
                ScrollView {
                    LazyVStack(spacing:0) {
                        ForEach(history ? ledger.entries : ledger.clients){e in row(e)}
                    }
                }.background(paper.opacity(0.53),in:RoundedRectangle(cornerRadius:8))
            }
        }.font(.system(size:13)).padding(18).background(Stock())
        .overlay(alignment:.topLeading){
            if choosing {
                Color.black.opacity(0.18).onTapGesture{choosing=false}
                ScrollView {
                    VStack(spacing:0){
                        ForEach(countries,id:\.self){s in
                            Button {
                                var a=b.draft
                                a.country=String(s.prefix(2))
                                b.update(a)
                                hint=""
                                choosing=false
                            } label:{Text(s).frame(width:185,height:29,alignment:.leading).contentShape(Rectangle())}
                            .buttonStyle(.plain)
                            Divider()
                        }
                    }
                }.frame(width:205,height:360).background(paper,in:RoundedRectangle(cornerRadius:8)).padding(.leading,18).padding(.top,96)
            }
        }
        .overlay {
            if let e=deleting {
                navy.opacity(0.45)
                VStack(spacing:16){
                    Text("Delete "+e.vat+" and all its checks?").bold()
                    Text("This removes the entire client history permanently.")
                    HStack {
                        Button("Keep client"){deleting=nil}
                        Button("Delete permanently"){b.remove(e.client);deleting=nil}.buttonStyle(Press(solid:true))
                    }
                }.padding(20).background(paper,in:RoundedRectangle(cornerRadius:10))
            }
        }
        .buttonStyle(Press()).foregroundStyle(navy).tint(navy)
        .task{if !c.isPreview {await b.load()}}
    }
    func submit(){
        guard !busy,!b.unsaved,deleting==nil,!choosing else{return}
        guard let vat=b.draft.vat else{hint="Enter 2–14 letters or digits including at least one digit.";return}
        if let id=b.draft.editing,b.ledger.clients.contains(where:{$0.vat==vat && $0.client != id}) {hint="This number already belongs to another client.";return}
        hint=""
        b.check(vat,editing:b.draft.editing,submitted:true)
    }
    func row(_ e:Stamp)->some View {
        VStack(alignment:.leading,spacing:5){
            HStack {
                Text(e.vat).font(.system(size:14,weight:.bold,design:.monospaced))
                Spacer()
                Text(e.mark.rawValue).bold().foregroundStyle(e.mark.ink).padding(.horizontal,5).padding(.vertical,2).overlay(RoundedRectangle(cornerRadius:4).strokeBorder(e.mark.ink,lineWidth:1.5))
            }
            if let n=e.name {Text(n).bold()}
            if let a=e.address ?? e.reason {Text(a)}
            HStack {
                Text(e.time).font(.system(size:12,weight:.medium,design:.monospaced))
                Spacer()
                if !history {
                    Button("Recheck"){hint="";b.check(e.vat,editing:e.client)}
                    Button("Edit"){hint="";b.update(Draft(country:String(e.vat.prefix(2)),number:String(e.vat.dropFirst(2)),editing:e.client))}
                    Button("Delete"){deleting=e}
                }
            }.disabled(busy || b.unsaved || b.draft.editing != nil)
            Rectangle().fill(navy.opacity(0.25)).frame(height:1).padding(.top,4)
        }.padding(.horizontal,10).padding(.top,9)
    }
}
