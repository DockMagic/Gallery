import SwiftUI
import DockMagicKit

struct Leather:ButtonStyle {
    var primary=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.semibold)).padding(.horizontal,10).frame(height:28)
            .foregroundStyle(primary ? paper:ink)
            .background(RoundedRectangle(cornerRadius:7).fill(primary ? wine:paper)
                .shadow(color:ink.opacity(0.25),radius:1,y:1))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(ink.opacity(0.26)))
            .brightness(configuration.isPressed ? -0.12:0)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var book=Book.shared
    @State var removing:String?
    @State var feedback=""
    @State var expanded=""
    func field(_ placeholder:String,_ path:WritableKeyPath<Ledger,String?>)->some View {
        TextField("",text:Binding(get:{book.ledger[keyPath:path] ?? ""},set:{book.ledger[keyPath:path]=$0;book.notice="";book.persist()}),prompt:Text(placeholder).foregroundColor(ink.opacity(0.65)))
            .textFieldStyle(.plain).padding(.horizontal,9).frame(height:30)
            .background(RoundedRectangle(cornerRadius:6).fill(paper.opacity(0.9).shadow(.inner(color:ink.opacity(0.25),radius:2,y:1))))
            .onSubmit{book.commit()}
    }
    var body:some View {
        let preview=c.isPreview
        let empty=preview ? c.previewState == .empty:book.ledger.domains.isEmpty
        let ledger=preview ? (empty ? Ledger():Ledger.example):book.ledger
        let busy=preview ? c.previewState == .loading:book.loading || !book.ready
        let broken = !preview && book.broken
        let summary=preview ? CheckSummary.preview(ledger,allFailed:c.previewState == .failed || busy,mixed:c.previewExample == "Partial results"):book.summary
        let unchecked=Set(summary.unchecked.map(\.id))
        let current=preview ? summary.chips.first : ledger.domains.first{$0.id==book.selected} ?? summary.chips.first
        VStack(spacing:12){
            HStack {
                Letter(grade:unchecked.contains(current?.id ?? "") ? .unknown:current?.badge ?? .unknown,event:nil,hover:false,down:false).frame(width:44,height:34)
                Text("Mail Seals").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                if summary.worst != nil {
                    VStack(alignment:.trailing,spacing:0){
                    Text("\(summary.weakCount) weak").font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(wine)
                        if !unchecked.isEmpty {Text("\(unchecked.count) unchecked").font(.system(size:12))}
                    }
                }
                if !empty {
                    Button(busy ? "Checking…":"Check all"){book.refresh()}.disabled(busy)
                }
            }
            if broken {
                Spacer()
                Wax(grade:.unknown).frame(height:112)
                Text("Couldn’t open your saved domains.")
                Button("Try again"){book.load()}
                Spacer()
            } else if busy && empty {
                Spacer()
                Wax(grade:.unknown).frame(height:112)
                Text("Opening your domains…")
                Spacer()
            } else {
                VStack(alignment:.leading,spacing:7){
                    HStack {
                        field("Domain name",\.draft)
                        field("Selector",\.key).frame(width:115)
                        Button(book.ledger.editing == nil ? "Add":"Save"){book.commit()}.buttonStyle(Leather(primary:true))
                        if book.ledger.editing != nil || !(book.ledger.draft ?? "").isEmpty || !(book.ledger.key ?? "").isEmpty {Button("Cancel"){book.edit(nil)}}
                    }
                    Text("DKIM needs a selector name. Leave it blank to skip the check.").font(.system(size:12))
                    if !book.notice.isEmpty {Text(book.notice).foregroundStyle(wine)}
                    if book.saveError {Button("Changes unsaved · Retry saving"){book.persist()}}
                }.padding(12).background(ink.opacity(0.08),in:RoundedRectangle(cornerRadius:10))
                if let d=current {
                    ScrollViewReader { proxy in
                    ScrollView(.horizontal,showsIndicators:false){
                        HStack{
                            ForEach(summary.chips){item in
                                Button {if book.ledger.editing != nil {book.notice="Finish or cancel your edit first.";return};book.selected=item.id;feedback="";expanded="";removing=nil} label:{
                                    HStack(spacing:4){
                                        Wax(grade:unchecked.contains(item.id) ? .unknown:item.badge).frame(width:21,height:21)
                                        Text(item.id)
                                    }
                                }
                                    .buttonStyle(Leather(primary:d.id==item.id)).fixedSize()
                            }
                        }.padding(2)
                    }.onChange(of:d.id,initial:true){_,id in proxy.scrollTo(id,anchor:.leading)}
                    }.frame(height:34)
                    HStack {
                        if removing==d.id {
                            Text("Delete this domain?").bold()
                            Spacer()
                            Button("Keep"){removing=nil}
                            Button("Delete"){book.delete(d.id);removing=nil;feedback=""}.buttonStyle(Leather(primary:true))
                        } else {
                            Text(busy ? "Checking public DNS…":unchecked.contains(d.id) ? "DNS unavailable · results may be old":d.checked.map{"Checked "+$0.formatted(.dateTime.locale(Locale(identifier:"en_US")).month().day().year().hour().minute())} ?? "Awaiting results").font(.system(size:12))
                            Spacer()
                            if !busy && unchecked.contains(d.id) {
                                Button("Retry"){book.refresh(only:d.id)}.buttonStyle(Leather(primary:true))
                            }
                            if book.ledger.editing == nil {
                                Button("Edit"){book.edit(d)}.disabled(!(book.ledger.draft ?? "").isEmpty || !(book.ledger.key ?? "").isEmpty)
                            }
                            Button("Delete"){removing=d.id}
                        }
                    }
                    ScrollView{
                        VStack(spacing:8){
                            ForEach(d.queries.map{$0.0},id:\.self){kind in
                                let data=d.records?.first{$0.kind==kind}
                                let hide=unchecked.contains(d.id)
                                row(preview && hide ? nil:data,kind,busy,preview ? nil:book.arrivals[d.id],hide)
                            }
                            Text("Weak includes missing seals. DKIM is separate. These checks read published rules and don’t verify delivery or signatures.").font(.system(size:12)).padding(.horizontal,6)
                        }.padding(.vertical,8)
                    }.id(d.id)
                } else {
                    Spacer()
                    HStack(spacing:16){
                        ForEach(["MX","SPF","DMARC"],id:\.self){kind in
                            VStack{Wax(grade:.unknown).frame(width:94,height:94);Text(kind).bold()}
                        }
                    }
                    Text("Add your first domain").font(.system(size:22,weight:.bold,design:.serif))
                    Text("Check where mail goes, who can send it and how to handle messages that fail.").multilineTextAlignment(.center).frame(width:300)
                    Spacer()
                }
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity).background(Paper(radius:16))
        .foregroundStyle(ink).font(.system(size:14)).buttonStyle(Leather()).tint(wine).environment(\.colorScheme,.light)
    }
    func row(_ r:Record?,_ kind:String,_ busy:Bool,_ event:Date?,_ hide:Bool)->some View {
        let grade:Grade=hide ? .unknown:r?.grade ?? .unknown
        let raw=r?.raw ?? ""
        return VStack(alignment:.leading,spacing:6){
            HStack(spacing:10){
                Stamp(grade:grade,event:kind=="DKIM" ? nil:event,index:Domain.seals.firstIndex(of:kind) ?? 0,raised:expanded==kind)
                    .frame(width:42,height:42).frame(width:66,height:66)
                VStack(alignment:.leading,spacing:3){
                    Text(kind).font(.system(size:17,weight:.bold,design:.serif))
                    Text((hide && r != nil && r?.grade != .unknown ? "Saved · ":"") + (r?.summary ?? (busy ? "Looking up records…":"DNS unavailable"))).font(.system(size:13,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                }
                Spacer()
                if !raw.isEmpty {
                    Button(expanded==kind ? "Close":"Details"){expanded=expanded==kind ? "":kind;feedback=""}
                }
            }
            if expanded==kind,let r,!raw.isEmpty {
                Text(raw).font(.system(size:12,design:.monospaced)).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
                Button(feedback.isEmpty ? "Copy raw record":feedback){
                    Task { do {try await DM.copy(raw);feedback="Copied"}catch{feedback="Copy failed · Retry"} }
                }
                ForEach(Array(r.explanations.enumerated()),id:\.offset){_,s in Text(s).font(.system(size:13)).fixedSize(horizontal:false,vertical:true)}
            }
        }.padding(.horizontal,10).padding(.vertical,6).background(paper.opacity(0.68),in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(ink.opacity(0.16)))
    }
}
