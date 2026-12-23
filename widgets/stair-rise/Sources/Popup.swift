import SwiftUI
import DockMagicKit

struct PaperButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:12,weight:.bold))
            .foregroundStyle(primary ? Color.chalk : .ink)
            .padding(.horizontal,10).frame(height:27)
            .background {
                RoundedRectangle(cornerRadius:5)
                    .fill(primary ? Color.ink : .chalk.opacity(configuration.isPressed ? 0.22 : 0.62))
                    .shadow(color:.ink.opacity(0.23),radius:0.7,y:1)
            }
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.ink.opacity(0.7)))
            .opacity(configuration.isPressed ? 0.76 : 1)
    }
}

struct StairRisePopup: View {
    let c: PopupContext
    @ObservedObject private var book = PlanBook.shared
    @State private var clearing = false
    @FocusState private var focus: String?
    var sheet: SheetState { c.isPreview ? .preview(c.previewState,c.previewExample) : book.state }
    var draft: Draft { sheet.draft ?? Draft() }
    var body: some View {
        VStack(spacing:9) {
            header
            HStack(spacing:13) {
                field("Total height",\.height)
                field("Available length",\.length)
                field("Preferred rise",\.preferred)
            }.disabled(sheet.draft == nil)
            ZStack {
                Kraft(grid:true)
                if draft.plan != nil {
                    StairDrawing(draft:draft,detailed:true,preview:c.isPreview,previewPhase:c.previewExample == "Building" ? 0.53 : 1)
                } else {
                    HStack(spacing:14) {
                        Sketch(detailed:true).frame(width:210,height:158)
                        instructions
                    }.padding(18)
                }
            }.frame(height:214)
                .overlay(DraftingBorder())
            if let plan = draft.plan {
                results(plan)
            } else {
                legend
            }
            Spacer(minLength:0)
            HStack(spacing:7) {
                Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(Color.rust)
                Text("Building codes differ. Check local requirements before building.").fontWeight(.semibold)
                Spacer()
            }.font(.system(size:13))
        }
        .padding(.horizontal,18).padding(.vertical,15)
        .frame(width:c.size.width,height:c.size.height)
        .background(Kraft())
        .foregroundStyle(Color.ink)
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview { await book.load() } }
    }
    var header: some View {
        HStack(spacing:8) {
            Text("Stair Rise").font(.system(size:28,weight:.bold,design:.serif))
            Canvas { g,size in
                let w = size.width
                g.line([(4,24),(w-4,24)],.ink,1.1)
                for i in 0...max(0,Int((w-8)/5)) {
                    let x = 4+CGFloat(i)*5
                    g.line([(x,24),(x,i.isMultiple(of:5) ? 12 : 19)],.ink,1)
                }
                if w > 126 { g.pencil(w*0.5-52,14,108,-5) }
            }.frame(minWidth:10,maxWidth:.infinity)
            if !c.isPreview && book.unsaved {
                Text("Unsaved").foregroundStyle(Color.rust).bold()
                Button("Retry save") { Task { await book.flush() } }.buttonStyle(PaperButton(primary:true))
            } else if clearing {
                Text("Clear this plan?").bold()
                Button("Cancel") { clearing = false }.buttonStyle(PaperButton())
                Button("Clear") { focus = nil; book.edit(Draft()); clearing = false }.buttonStyle(PaperButton(primary:true))
            } else if !draft.blank {
                Button("Clear plan") { clearing = true }.buttonStyle(PaperButton())
            }
        }.frame(height:34)
    }

    func field(_ title:String,_ key:WritableKeyPath<Draft,String>) -> some View {
        let invalid = !draft[keyPath:key].isEmpty && Measure.hundredths(draft[keyPath:key]) == nil
        return VStack(alignment:.leading,spacing:4) {
            Text(title).font(.system(size:13,weight:.semibold))
            HStack(spacing:5) {
                TextField(title,text:Binding(get:{ draft[keyPath:key] },set:{ string in
                    guard !c.isPreview else { return }
                    var next = draft
                    next[keyPath:key] = String(string.prefix(2048))
                    next.count = nil
                    clearing = false
                    book.edit(next)
                }),prompt:Text("Enter").foregroundColor(.ink.opacity(0.65)))
                .textFieldStyle(.plain).focused($focus,equals:title)
                .font(.system(size:18,weight:.semibold,design:.monospaced))
                .onSubmit { focus = key == \.height ? "Available length" : key == \.length ? "Preferred rise" : nil }
                Text("mm").font(.system(size:12,weight:.bold)).opacity(0.8)
            }.padding(.horizontal,10).frame(height:36)
                .background(RoundedRectangle(cornerRadius:5).fill(.linearGradient(colors:[Color.chalk.opacity(0.52),.chalk.opacity(0.84)],startPoint:.top,endPoint:.bottom)))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(invalid ? Color.rust : .ink.opacity(focus == title ? 1 : 0.6),lineWidth:invalid || focus == title ? 2 : 1))
        }
    }

    @ViewBuilder var instructions: some View {
        VStack(alignment:.leading,spacing:9) {
            switch sheet {
            case .failed:
                Text("Plan unavailable").font(.system(size:21,weight:.bold,design:.serif))
                Text("Your saved measurements couldn’t be read. Editing is paused to keep them intact.")
                Button("Try again") { Task { await book.load() } }.buttonStyle(PaperButton(primary:true))
            case .loading:
                Text("Opening your plan").font(.system(size:21,weight:.bold,design:.serif))
                Text("Reading your measurements from this Mac.")
            case .ready(let d):
                Text(d.issue == nil ? "Plan your flight" : "Check the sizes")
                    .font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(d.issue == nil ? Color.ink : .rust)
                Text(d.issue ?? "Enter the three measurements above to draw the steps and compare equal risers.")
            }
        }.font(.system(size:14,weight:.medium)).fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
    }

    var legend: some View {
        VStack(alignment:.leading,spacing:13) {
            Text("Measuring a straight stair").font(.system(size:20,weight:.bold,design:.serif))
            ForEach([("Total height","Measure vertically between finished levels."),
                     ("Available length","Measure the maximum horizontal run."),
                     ("Preferred rise","Choose the height you’d like for each step.")],id:\.0) { title, detail in
                HStack(spacing:12) {
                    Text(title).fontWeight(.bold).frame(width:121,alignment:.leading)
                    Text(detail)
                }.font(.system(size:14))
            }
            Rectangle().fill(Color.ink.opacity(0.45)).frame(height:1)
            Text("Comfort check").font(.system(size:17,weight:.bold,design:.serif))
            Text("Twice the rise plus one going should be 550–700 mm. The top landing counts as the final step, so there’s one fewer tread than risers.")
                .font(.system(size:14)).fixedSize(horizontal:false,vertical:true)
        }.frame(maxWidth:.infinity,alignment:.leading).padding(.vertical,6)
    }

    func choose(_ n:Int) {
        guard !c.isPreview else { return }
        var next = draft
        next.count = n
        clearing = false
        book.edit(next)
    }

    func results(_ plan:LayoutPlan) -> some View {
        let flight = plan.active
        return VStack(spacing:7) {
            HStack(spacing:0) {
                metric("\(flight.treads) " + (flight.treads == 1 ? "tread" : "treads"),"\(flight.steps) steps")
                metric("Total run",Measure.label(flight.run)+" mm")
                metric("Spare length",Measure.label(flight.spare)+" mm")
                metric("Pitch",Measure.label(flight.pitch)+"°")
                metric("Est. stringer",Measure.label(flight.stringer)+" mm")
            }.frame(height:44)
            Rectangle().fill(Color.ink.opacity(0.47)).frame(height:1)
            HStack {
                Text("Compare steps (mm)").font(.system(size:18,weight:.bold,design:.serif))
                Spacer()
                Text("Comfort   2 × rise + going   ·   550–700 mm").font(.system(size:13,weight:.bold))
            }
            VStack(spacing:1) {
                columns(["Steps","Rise","Going","Run","Spare","Sum","Comfort"],header:true,selected:false)
                ForEach(plan.options,id:\.steps) { f in
                    let selected = f.steps == plan.chosen
                    Button { choose(f.steps) } label: {
                        columns([String(f.steps),Measure.label(f.rise),Measure.label(f.going),Measure.label(f.run),Measure.label(f.spare),f.comfortText,f.verdict],header:false,selected:selected)
                            .frame(height:30)
                            .background(RoundedRectangle(cornerRadius:4).fill(selected ? Color.ink : .chalk.opacity(0.43)))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                    .accessibilityLabel("\(f.steps) steps, rise \(Measure.label(f.rise)) mm, going \(Measure.label(f.going)) mm, run \(Measure.label(f.run)) mm, spare \(Measure.label(f.spare)) mm, comfort \(f.comfortText) mm, \(f.verdict)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            HStack(spacing:7) {
                if let pass = plan.passing {
                    let range = pass.lowerBound == pass.upperBound ? "\(pass.lowerBound)" : "\(pass.lowerBound)–\(pass.upperBound)"
                    let target = min(pass.upperBound,max(pass.lowerBound,plan.nearest))
                    if pass.contains(plan.chosen) {
                        Text("Steps in range  \(range)").bold().foregroundStyle(Color.pine)
                    } else {
                        Button("Passing steps  \(range)") { choose(target) }.buttonStyle(PaperButton(primary:true))
                    }
                } else { Text("No counts pass").bold().foregroundStyle(Color.rust) }
                Spacer()
                if plan.chosen != plan.nearest {
                    Button("Closest rise · \(plan.nearest) steps") { choose(plan.nearest) }.buttonStyle(PaperButton())
                } else {
                    Text("Closest to preferred rise").fontWeight(.medium)
                }
            }.font(.system(size:12)).frame(height:27)
            Text(plan.options.contains(where: { $0.shortOnSpace })
                 ? "A pass needs at least 150 mm of going. High means the rise is too large even at 150 mm."
                 : "Top landing counts as the last step. The stringer estimate is the floor-to-landing diagonal.")
                .font(.system(size:11.5,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func metric(_ name:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text(name).font(.system(size:12,weight:.semibold))
            Text(value).font(.system(size:16,weight:.bold,design:.serif)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.78).frame(maxWidth:.infinity,alignment:.leading)
    }
    func columns(_ cells:[String],header:Bool,selected:Bool) -> some View {
        HStack(spacing:0) {
            ForEach(cells.indices,id:\.self) { i in
                let pass = cells[i] == "Pass"
                HStack(spacing:4) {
                    if i == 0 && selected { Image(systemName:"arrowtriangle.right.fill").font(.system(size:10)) }
                    if i == 6 && !header { Image(systemName:pass ? "checkmark.circle.fill" : "xmark.circle.fill") }
                    Text(cells[i]).minimumScaleFactor(0.84)
                }.frame(width:[53,76,72,85,85,78,75][i])
                    .foregroundStyle(selected ? Color.chalk : i != 6 || header ? .ink : pass ? .pine : .rust)
            }
        }.font(.system(size:header ? 12 : 13,weight: .bold,design:header ? .default : .monospaced)).lineLimit(1)
            .padding(.vertical,header ? 3 : 0)
    }
}

struct DraftingBorder: View {
    var body: some View {
        Canvas { g,size in
            let w = size.width, h = size.height
            g.stroke(Path(CGRect(x:0.7,y:0.7,width:w-1.4,height:h-1.4)),with:.color(.ink.opacity(0.72)),lineWidth:1.3)
            for x in [7.0,w-7] {
                for y in [7.0,h-7] {
                    g.line([(x-4,y),(x+4,y)],.ink,1.2)
                    g.line([(x,y-4),(x,y+4)],.ink,1.2)
                }
            }
        }.allowsHitTesting(false)
    }
}
