import SwiftUI

struct Stamp: ButtonStyle {
    var filled = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c:Configuration) -> some View {
        c.label.font(.system(size:13,weight:.bold))
            .padding(.horizontal,10).frame(height:28)
            .foregroundStyle(filled ? Ink.light : Ink.pen)
            .background(filled ? Ink.blue : Ink.light.opacity(0.38),in:RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(filled ? Ink.blue : Ink.pen,lineWidth:1))
            .opacity(enabled ? c.isPressed ? 0.65 : 1 : 0.48)
            .contentShape(Rectangle())
    }
}

struct Entry: View {
    let label:String
    @Binding var value:String
    var placeholder = ""
    var invalid = false
    @FocusState private var focus: Bool
    var body:some View {
        TextField(label,text:$value,prompt:Text(placeholder).foregroundColor(Ink.pen.opacity(0.65)))
            .textFieldStyle(.plain).focused($focus).font(Ink.mono(value.count > 11 ? 10 : value.count > 9 ? 11 : 13))
            .padding(.horizontal,5).frame(height:27)
            .background(Ink.light.opacity(focus ? 0.96 : 0.58))
            .overlay(alignment:.bottom) {
                Rectangle().fill(invalid ? Ink.red : focus ? Ink.blue : Ink.pen.opacity(0.55)).frame(height:focus || invalid ? 2 : 1)
            }.help(value.isEmpty ? label : label + "  " + value)
    }
}

struct Tick: View {
    let checked:Bool
    var body:some View {
        RoundedRectangle(cornerRadius:2).fill(checked ? Ink.blue : Ink.light.opacity(0.44))
            .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(checked ? Ink.blue : Ink.pen,lineWidth:1.3))
            .overlay {
                if checked { Image(systemName:"checkmark").font(.system(size:12,weight:.black)).foregroundStyle(Ink.light).transition(.scale.combined(with:.opacity)) }
            }.frame(width:18,height:18)
    }
}

struct PlannerPopup:View {
    @ObservedObject var model:Bench
    @State private var highlight:Int?
    @Environment(\.accessibilityReduceMotion) var reduced
    private var job:Job { model.job }
    private var plan:LayoutPlan { model.plan }
    private var sheet:Sheet? { plan.sheets.indices.contains(model.page) ? plan.sheets[model.page] : nil }
    private var rule:some View { Rectangle().fill(Ink.pen).frame(height:1) }

    var body:some View {
        VStack(spacing:0) {
            header.frame(height:55)
            rule
            if model.phase == .ready {
                stock.frame(height:50)
                rule
                layout.frame(height:325)
                rule
                listHead.frame(height:42)
                columns.frame(height:21)
                parts
                rule
                foot.frame(height:31)
            } else {
                let failed = model.phase == .failed
                EmptyDrawing(heading:failed ? "Couldn’t open the cut list" : "Opening the cut list",
                             note:failed ? "Your saved list hasn’t been changed." : "Reading the plan saved on this Mac.",large:true)
                if failed {
                    Button("Try again") { Task { await model.load(retry:true) } }.buttonStyle(Stamp(filled:true)).padding(14)
                }
            }
        }
        .foregroundStyle(Ink.pen)
        .padding(.horizontal,21).padding(.vertical,14)
        .background {
            Kraft().overlay {
                Rectangle().strokeBorder(Ink.pen.opacity(0.8),lineWidth:1.2).padding(9)
                Rectangle().strokeBorder(Ink.pen.opacity(0.48),lineWidth:0.6).padding(12)
            }
        }.environment(\.colorScheme,.light)
        .task { await model.load() }
    }

    var header:some View {
        HStack(spacing:12) {
            Text("Cut Planner").font(Ink.title(30))
            Canvas { g,_ in g.pencil(x:2,y:27,length:92,angle:-12) }.frame(width:98,height:37)
            Spacer(minLength:0)
            if model.phase == .ready {
                metric(String(plan.sheets.count),"SHEETS")
                divider
                metric(plan.percent,"WASTE")
                divider
                metric("\(model.done)/\(plan.count)","CUT")
            }
        }.padding(.horizontal,4)
    }
    var divider:some View { Rectangle().fill(Ink.pen.opacity(0.52)).frame(width:1,height:33) }
    func metric(_ value:String,_ title:String) -> some View {
        VStack(spacing:0) {
            Text(value).font(Ink.mono(value.count > 7 ? 16 : 22,.bold)).foregroundStyle(Ink.blue)
            Text(title).font(Ink.mono(11,.bold)).tracking(1)
        }.frame(minWidth:78)
    }
    func stockField(_ title:String,_ path:WritableKeyPath<Job,String>,_ sample:String) -> some View {
        let v = job[keyPath:path]
        return Entry(label:title,value:Binding(get:{model.job[keyPath:path]},set:{ value in model.change { $0[keyPath:path] = value } }),
                     placeholder:sample,invalid:!v.isEmpty && job.measure(v,zero:path == \.blade) == nil)
            .frame(width:104)
    }
    var stock: some View {
        HStack(spacing:9) {
            Text("Sheet").font(Ink.title(17))
            stockField("Sheet length",\.length,"Length")
            Text("×").font(Ink.mono(16))
            stockField("Sheet width",\.width,"Width")
            Spacer()
            Text("Blade width").font(.system(size:13,weight:.bold))
            stockField("Blade width",\.blade,"Kerf")
            Spacer()
            Button { model.export() } label: {
                Label(model.exporting ? "Saving" : "Save CSV",systemImage:"square.and.arrow.down").fixedSize()
            }.buttonStyle(Stamp()).fixedSize().disabled(job.parts.isEmpty || model.exporting)
        }.padding(.horizontal,4)
    }
    func step(_ dir:Int) -> some View {
        let target = model.page+dir
        return Button {
            if plan.sheets.indices.contains(target) { model.page = target; highlight = nil }
        } label: {
            Image(systemName:dir < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:12,weight:.black)).frame(width:24,height:23)
                .background(Ink.light.opacity(0.46),in:RoundedRectangle(cornerRadius:3))
        }.buttonStyle(.plain).disabled(!plan.sheets.indices.contains(target))
            .accessibilityLabel(dir < 0 ? "Previous sheet" : "Next sheet")
    }
    var layout:some View {
        HStack(spacing:0) {
            VStack(spacing:0) {
                HStack(spacing:7) {
                    if sheet != nil {
                        step(-1)
                        if plan.sheets.count > 10 {
                            SheetNumber(model:model).id(model.page)
                        } else {
                            Text("Sheet \(model.page+1) of \(plan.sheets.count)").font(Ink.mono(13,.bold))
                        }
                        step(1)
                    } else { Text("Sheet layout").font(Ink.title(16)) }
                    Spacer()
                    if let pieces = sheet?.pieces, let i = pieces.firstIndex(where:{ $0.id == highlight }) {
                        let piece = pieces[i]
                        Text("\(i+1)  " + job.parts[piece.row].label(piece.row)).font(Ink.mono(12,.bold))
                            .foregroundStyle(Ink.red).lineLimit(1).truncationMode(.middle)
                    } else {
                        Canvas { g,s in g.hatch(CGRect(origin:.zero,size:s),pitch:4) }.frame(width:17,height:12)
                        Text("Offcut").font(.system(size:12,weight:.medium))
                        Text("↔ Grain").font(.system(size:12,weight:.semibold))
                    }
                }.padding(.horizontal,7).frame(height:32)
                if let sheet, let stock = plan.stock {
                    WorkpieceMap(sheet:sheet,board:stock,job:job,highlight:highlight,
                                 immediate:model.preview || reduced)
                        .id(sheet.drawingID)
                        .transition(.identity)
                } else {
                    EmptyDrawing(heading:plan.stockIssue ?? (job.parts.isEmpty ? "Add your first part" : "No pieces fit yet"),
                                 note:plan.stockIssue != nil ? "Use the same unit for every measurement." : "Set the length, width and quantity below.")
                }
            }
            Rectangle().fill(Ink.pen).frame(width:1)
            VStack(alignment:.leading,spacing:0) {
                HStack {
                    Text("Cut checklist").font(Ink.title(15)).fixedSize()
                    Spacer()
                    if let sheet { Text(String(sheet.pieces.count)).font(Ink.mono(13,.bold)).foregroundStyle(Ink.red) }
                }.padding(.horizontal,7).frame(height:32)
                if let sheet {
                    ScrollView {
                        LazyVStack(spacing:0) {
                            ForEach(Array(sheet.pieces.enumerated()),id:\.element.id) { n,piece in
                                checkRow(piece,n+1)
                            }
                        }
                    }.id(model.page)
                } else {
                    VStack(alignment:.leading,spacing:17) {
                        tip("1","Measure your stock and set the blade width.")
                        tip("2","Add parts. Lock grain to keep lengths aligned.")
                        tip("3","Tick off each piece here as you cut.")
                    }.padding(13).frame(maxHeight:.infinity)
                }
            }.frame(width:180).background(Ink.light.opacity(0.22))
        }
    }
    func tip(_ n:String,_ s:String) -> some View {
        HStack(alignment:.top,spacing:8) {
            Text(n).font(Ink.mono(13,.bold)).foregroundStyle(Ink.light).frame(width:22,height:22).background(Ink.red,in:Circle())
            Text(s).font(.system(size:13,weight:.medium)).fixedSize(horizontal:false,vertical:true)
        }
    }
    func checkRow(_ piece:Piece,_ number:Int) -> some View {
        let p = job.parts.indices.contains(piece.row) ? job.parts[piece.row] : Part(), cut = p.isCut(piece.copy,comma:job.comma)
        let length = job.show(piece.rect.w), width = job.show(piece.rect.h)
        let dimensions = length + (length.count+width.count > 12 ? "\n× " : " × ") + width
        let label = p.label(piece.row) + (p.quantity == "1" ? "" : " · \(piece.copy+1)")
        return Button {
            withAnimation(reduced ? nil : .easeOut(duration:0.14)) { model.mark(piece) }
        } label: {
            HStack(spacing:7) {
                Tick(checked:cut)
                Text(String(number)).font(Ink.mono(12,.heavy)).frame(minWidth:22,minHeight:23)
                    .background(Ink.stain[piece.row % Ink.stain.count]).overlay(Rectangle().strokeBorder(Ink.pen.opacity(0.6)))
                VStack(alignment:.leading,spacing:1) {
                    HStack(spacing:3) {
                        Text(label).lineLimit(1).truncationMode(.middle).font(.system(size:13,weight:.bold))
                        if piece.turned { Image(systemName:"rotate.right").font(.system(size:11,weight:.bold)) }
                    }
                    Text(dimensions).font(Ink.mono(11)).fixedSize(horizontal:false,vertical:true)
                }
                Spacer(minLength:0)
            }.padding(.horizontal,7).frame(minHeight:41).contentShape(Rectangle())
                .background(highlight == piece.id ? Ink.light.opacity(0.62) : Color.clear)
                .overlay(alignment:.top) { rule.opacity(0.24) }
        }.buttonStyle(.plain)
            .onHover { inside in highlight = inside ? piece.id : nil }
            .help(label + "  " + dimensions + (piece.turned ? "  Rotated 90°" : ""))
            .accessibilityValue(cut ? "Cut" : "Uncut")
    }
    var listHead:some View {
        HStack(spacing:10) {
            Text("Parts").font(Ink.title(20))
            Text(String(job.parts.count)).font(Ink.mono(13,.bold)).foregroundStyle(Ink.red)
            if let (_,p) = model.removed, job.parts.count < Job.maxParts {
                Button("Undo delete") {
                    if let (i,part) = model.removed {
                        model.change { $0.parts.insert(part,at:min(i,$0.parts.count)) }
                        model.removed = nil
                    }
                }.buttonStyle(Stamp()).help("Restore " + p.name)
            }
            Spacer()
            if !plan.issues.isEmpty {
                Text("\(plan.issues.count) excluded").font(Ink.mono(12,.bold)).foregroundStyle(Ink.red)
            }
            Button {
                guard job.parts.count < Job.maxParts else { return }
                model.change { $0.parts.append(Part()) }
            } label: {
                Label(job.parts.count < Job.maxParts ? "Add part" : "150 part limit",systemImage:"plus")
            }.disabled(job.parts.count >= Job.maxParts).buttonStyle(Stamp(filled:true))
        }.padding(.horizontal,4)
    }
    var columns:some View {
        HStack(spacing:8) {
            Text("PART NAME").frame(maxWidth:.infinity,alignment:.leading).padding(.leading,21)
            Text("LENGTH").frame(width:100,alignment:.leading)
            Text("WIDTH").frame(width:100,alignment:.leading)
            Text("QTY").frame(width:58,alignment:.leading)
            Text("LOCK GRAIN").frame(width:80)
            Text("STATUS").frame(width:110,alignment:.leading)
            Color.clear.frame(width:24)
        }.font(Ink.mono(11,.bold)).padding(.horizontal,7).frame(maxHeight:.infinity).background(Ink.pen.opacity(0.11))
    }
    var parts:some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing:0) {
                    if job.parts.isEmpty {
                        VStack(spacing:8) {
                            Text("No parts yet").font(Ink.title(17))
                            Text("Choose Add part to start your cut list.").font(.system(size:13))
                        }.frame(maxWidth:.infinity).frame(height:136).background(DrawingGrid())
                    }
                    ForEach(Array(job.parts.enumerated()),id:\.element.id) { i,p in
                        row(i,p).id(p.id)
                    }
                }
            }.onChange(of:job.parts.count) { old,new in
                if new > old, let last = job.parts.last { reader.scrollTo(last.id,anchor:.bottom) }
            }
        }
    }
    func field(_ p:Part,_ key:WritableKeyPath<Part,String>,_ title:String, fallback:String = "") -> some View {
        Entry(label:title,value:Binding(get:{p[keyPath:key]},set:{ val in model.edit(p.id){ $0[keyPath:key] = val } }),placeholder:fallback)
    }
    func row(_ i:Int,_ p:Part) -> some View {
        let issue = plan.issues[i]
        return HStack(spacing:8) {
            HStack(spacing:6) {
                Rectangle().fill(Ink.stain[i % Ink.stain.count]).frame(width:15,height:22)
                    .overlay(Rectangle().strokeBorder(Ink.pen.opacity(0.55)))
                field(p,\.name,"Name",fallback:"Part \(i+1)")
            }
            field(p,\.length,"Length").frame(width:100)
            field(p,\.width,"Width").frame(width:100)
            field(p,\.quantity,"Quantity").frame(width:58)
            Button { model.edit(p.id) { $0.grain.toggle() } } label: {
                Tick(checked:p.grain).frame(width:80,height:30).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Lock grain").accessibilityValue(p.grain ? "On" : "Off")
                .help("Keep part length parallel to sheet length")
            Text(issue ?? (p.grain ? "Along length" : "May rotate")).font(.system(size:12,weight:.semibold))
                .foregroundStyle(issue == nil ? Ink.blue : Ink.red).frame(width:110,alignment:.leading)
            Button {
                if let index = job.parts.firstIndex(where: { $0.id == p.id }) {
                    model.removed = (index,p)
                    model.change { $0.parts.remove(at:index) }
                }
            } label: {
                Image(systemName:"trash").font(.system(size:13,weight:.semibold)).frame(width:24,height:26).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Delete " + p.label(i)).accessibilityLabel("Delete " + p.label(i))
        }.padding(.horizontal,7).frame(height:36).overlay(alignment:.bottom) { rule.opacity(0.2) }
    }
    var foot:some View {
        HStack {
            if model.unsaved {
                Text("Changes haven’t been saved.").foregroundStyle(Ink.red)
                Button("Retry save") { model.save() }.buttonStyle(Stamp())
            } else if !model.notice.isEmpty { Text(model.notice).foregroundStyle(Ink.blue) }
            else if let problem = plan.stockIssue, !job.length.isEmpty && !job.width.isEmpty {
                Text(problem + ". Use positive sizes and a smaller blade.").foregroundStyle(Ink.red)
            } else if plan.issues.values.contains("Check size") {
                Text("Sizes up to 1,000,000 · Use up to 3 decimals or fractions like 1/8.").foregroundStyle(Ink.red)
            } else {
                Text(job.comma ? "Use one unit throughout · 12,5 or 12 1/2" : "Use one unit throughout · 12.5 or 12 1/2")
            }
            Spacer()
            Text("Waste includes blade cuts").foregroundStyle(Ink.pen)
        }.font(.system(size:12,weight:.medium)).padding(.horizontal,5)
    }
}

struct SheetNumber:View {
    @ObservedObject var model:Bench
    @State private var draft:String?
    @FocusState private var focus:Bool
    var body:some View {
        HStack(spacing:4) {
            Text("Sheet")
            TextField("Sheet number",text:Binding(get:{draft ?? String(model.page+1)},set:{ draft = $0 }))
                .textFieldStyle(.plain).multilineTextAlignment(.center)
                .frame(width:40,height:22).background(Ink.light.opacity(0.8))
                .focused($focus)
                .onSubmit {
                    if let n = Int(draft ?? ""), (1...max(1,model.plan.sheets.count)).contains(n) {
                        model.page = n-1
                    }
                    draft = nil
                    focus = false
                }.onChange(of:focus) { _,focused in if !focused { draft = nil } }
                .help("Type a sheet number and press Return")
            Text("of " + String(model.plan.sheets.count))
        }.font(Ink.mono(13,.bold))
    }
}
