import DockMagicKit
import SwiftUI

struct SnipCalendar:DockWidget {
    let id = "snip-calendar"
    let name = "Snip Calendar"
    let symbol = "scissors"
    var tileWidth:TileWidth {.extraWide}
    var handlesGlyphTier:Bool {true}
    var tileChrome:TileChrome {.fullBleed}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Edit months","All tracks","Snip"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:690,height:532)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {SnipTile(c:c)}
    func popup(_ c:PopupContext)->some View {Panel(c:c)}
}
struct SnipTile:View {
    let c:TileContext
    @ObservedObject var model = Garden.shared
    var body:some View {
        let (p,state) = model.display(c.isPreview,c.previewState,c.previewExample)
        let w = c.size.width,h = c.size.height
        let wide = w > h*1.65
        let small = h < 50
        let status = state == .loading ? "Loading" : state == .failed ? "Retry" : p.book.plants.isEmpty ? "Set up" : nil
        let first = p.due.first?.name ?? "Pruning"
        let title = status ?? p.count
        let sample = c.isPreview && c.previewExample == "Snip"
        let art = Wheel(plan:p,cuts:c.isPreview ? (sample ? Array(p.book.plants.prefix(1).map(\.id)) : []) : model.cuts,sampleTime:sample ? 0.84 : nil)
        let shape = RoundedRectangle(cornerRadius:min(14,h*0.24))
        ZStack {
            Paper()
            if wide {
                HStack(spacing:3){
                    art.frame(width:h-6,height:h-6)
                    let roomy = h >= 76
                    VStack(alignment:roomy ? .center : .leading,spacing:0){
                        if !small {Text("PRUNING · "+months[p.month].uppercased()).font(.system(size:max(10,h*0.16),weight:.heavy)).foregroundStyle(rust)}
                        Text(title).font(.system(size:max(12,h*(status == nil ? 0.37 : 0.27)),weight:.bold,design:.serif)).minimumScaleFactor(0.75)
                        if roomy && p.due.count > 1 {
                            Text(p.due.prefix(2).map(\.name).joined(separator:" · "))
                                .font(.system(size:h*0.165,weight:.semibold)).minimumScaleFactor(0.8)
                        } else if h >= 26 {Text(status == nil ? first : small ? "Plants" : "Snip Calendar").font(.system(size:max(10,h*0.2),weight:.semibold))}
                    }.frame(maxWidth:.infinity,alignment:roomy ? .center : .leading)
                }.padding(.horizontal,4)
            } else if h >= 43 {
                VStack(spacing:0){
                    art.frame(height:h*0.43)
                    Text(title).font(.system(size:h*0.26,weight:.bold,design:.serif)).minimumScaleFactor(0.7)
                    Text(status == nil ? first : "Snip Calendar").font(.system(size:max(10,h*0.16),weight:.semibold))
                }.padding(.horizontal,4)
            } else {
                let tiny = w < 43
                VStack(spacing:0){
                    HStack(spacing:0){
                        art.frame(width:tiny ? 11 : h-14,height:tiny ? 11 : h-14)
                        Text(status == nil ? "\(p.due.count) due" : (state == .loading ? "Wait" : state == .failed ? "Retry" : "Add"))
                            .font(.system(size:tiny ? 11 : 13,weight:.bold).width(.condensed)).minimumScaleFactor(0.8)
                    }.frame(height:h-12)
                    Text(status == nil ? first : "Plants").font(.system(size:10,weight:.semibold).width(.condensed)).frame(height:10)
                }.padding(.horizontal,2)
            }
        }.lineLimit(1).foregroundStyle(ink).clipShape(shape)
        .overlay(shape.strokeBorder(c.isPressed ? rust : c.isPopupOpen ? pine : c.isHovered ? cream : ink.opacity(0.5),lineWidth:c.isPressed || c.isPopupOpen ? 3 : c.isHovered ? 2 : 1))
        .scaleEffect(c.isPressed ? 0.94 : 1)
        .tileValue("Pruning, "+title+", "+first)
        .task {if !c.isPreview && model.phase == .loading {await model.load()}}
    }
}
struct Press:ButtonStyle {
    var selected = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.padding(.horizontal,9).frame(minHeight:28)
            .foregroundStyle(selected ? cream : ink)
            .background(RoundedRectangle(cornerRadius:7).fill(selected ? pine : cream.opacity(0.76)).shadow(color:ink.opacity(0.32),radius:0.6,y:1.5))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = Garden.shared
    @State var picking = false
    @State var confirming = false
    @State var hovered:UUID?
    @Environment(\.accessibilityReduceMotion) var reduced
    func change(_ b:Book){if !c.isPreview {model.change(b)}}
    func draft(_ p:Plant?){
        var b = model.book
        b.draft = p
        confirming = false
        change(b)
    }
    var body:some View {
        let (plan,state) = model.display(c.isPreview,c.previewState,c.previewExample)
        let b = plan.book
        VStack(spacing:12){
            HStack {
                Text("Snip Calendar").font(.system(size:27,weight:.bold,design:.serif))
                Spacer()
                if state == .ready && b.draft == nil {
                    Text("Hemisphere")
                    ForEach([false,true],id:\.self){ south in
                        Button(south ? "South":"North"){var copy = b;copy.south = south;change(copy)}.buttonStyle(Press(selected:b.southern == south))
                    }
                }
            }
            Divider().overlay(ink.opacity(0.5))
            HStack(spacing:16){
                VStack(spacing:6){
                    let sample = c.isPreview && c.previewExample == "Snip"
                    let focus = sample ? b.plants.first?.id : hovered
                    Wheel(plan:plan,large:true,hovered:focus,cuts:c.isPreview ? (sample ? b.plants.prefix(1).map(\.id) : []) : model.cuts,sampleTime:sample ? 0.84 : nil).frame(width:364,height:364)
                    Text(b.plants.isEmpty || picking || b.draft != nil ? "Your pruning year" : "Hover over a plant to highlight its track")
                    HStack(spacing:8){
                        ForEach(0..<4,id:\.self){ i in
                            HStack(spacing:3){Circle().fill(dyes[i]).frame(width:9,height:9);Text(["Winter","Spring","Summer","Autumn"][i])}
                        }
                    }.font(.system(size:11,weight:.medium))
                }
                VStack(alignment:.leading,spacing:9){
                    if state != .ready {
                        heading(state == .failed ? "Garden unavailable":"Opening your garden")
                        if state == .failed {
                            Text("Your saved calendar could not be read. It has been left untouched.")
                            Button("Try again"){Task{await model.load()}}
                        }
                    } else if let item = b.draft {editor(item,b)}
                    else if picking || b.plants.isEmpty {picker(b)}
                    else {
                        heading(months[plan.month]+" · "+plan.count+" due")
                        ScrollView {
                            LazyVStack(alignment:.leading,spacing:6){
                                ForEach(Array(b.plants.enumerated()).sorted{ priority($0.element,plan) < priority($1.element,plan) },id:\.element.id){ i,p in
                                    row(p,i,plan)
                                }
                            }.padding(.bottom,3)
                        }
                        Button("Choose or add plants"){picking = true}.buttonStyle(Press(selected:true))
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            }
            if !model.warning.isEmpty {Button(model.warning){model.flush()}}
        }.padding(18).frame(width:690,height:532).background(Paper())
        .font(.system(size:13,weight:.semibold)).foregroundStyle(ink).buttonStyle(Press()).environment(\.colorScheme,.light)
    }
    func heading(_ t:String)->some View {Text(t).font(.system(size:20,weight:.bold,design:.serif)).foregroundStyle(pine)}
    func priority(_ p:Plant,_ plan:Plan)->Int {plan.key(p) == nil ? 2 : plan.done(p) ? 1 : 0}
    func row(_ p:Plant,_ i:Int,_ plan:Plan)->some View {
        HStack(spacing:6){
            Text(String(i+1)).font(.system(size:12,weight:.bold)).foregroundStyle(.white)
                .padding(4).frame(minWidth:22,minHeight:22).background(trackColor(i),in:Capsule())
            if plan.key(p) != nil {
                Button {
                    if !c.isPreview {model.tick(p,in:plan,reduced:reduced)}
                } label:{Image(systemName:plan.done(p) ? "checkmark.square.fill":"square").font(.system(size:18))}
                .buttonStyle(Press(selected:plan.done(p))).accessibilityLabel(plan.done(p) ? "Undo pruning":"Finish pruning")
            }
            VStack(alignment:.leading,spacing:2){
                Text(p.name).strikethrough(plan.done(p)).fixedSize(horizontal:false,vertical:true)
                Text(p.labels(plan.book.southern)).font(.system(size:12))
                if p.kind == 1 {Text("Just after flowering").foregroundStyle(rust)}
            }
            Spacer(minLength:0)
            Button("Edit"){draft(p)}
        }.padding(7).background(cream.opacity(plan.key(p) == nil ? 0.27 : 0.7),in:RoundedRectangle(cornerRadius:9))
        .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(trackColor(i),lineWidth:hovered == p.id ? 2 : 0))
        .onHover { over in
            if over { hovered = p.id } else if hovered == p.id {hovered = nil}
        }
        .onDisappear {if hovered == p.id {hovered = nil}}
    }
    @ViewBuilder func picker(_ b:Book)->some View {
        HStack{heading("What do you grow?");Spacer();if !b.plants.isEmpty {Button("Done"){picking = false}}}
        ScrollView{
            VStack(spacing:3){
                ForEach(Plant.names.indices,id:\.self){ i in
                    let existing = b.plants.first{$0.kind == i}
                    Button{
                        if let existing {draft(existing)}
                        else {var copy = b;copy.put(.preset(i));change(copy);picking = true}
                    } label:{
                        HStack{
                            Image(systemName:existing == nil ? "square":"checkmark.square.fill")
                            VStack(alignment:.leading,spacing:0){
                                Text(Plant.names[i])
                                Text(existing == nil ? Plant.tips[i] : "Edit or remove").font(.system(size:11))
                            }
                            Spacer()
                        }.padding(.vertical,1)
                    }.buttonStyle(Press(selected:existing != nil))
                }
            }.padding(.bottom,3)
        }
        Button("Add my own plant"){draft(Plant(name:"",times:[]))}.buttonStyle(Press(selected:true))
    }
    @ViewBuilder func editor(_ p:Plant,_ b:Book)->some View {
        let exists = b.plants.contains{$0.id == p.id}
        heading(exists ? "Edit plant":"New plant")
        TextField("Plant name",text:Binding(get:{model.book.draft?.name ?? p.name},set:{s in var item = model.book.draft ?? p;item.name = s;draft(item)}))
            .textFieldStyle(.plain).padding(9).background(cream,in:RoundedRectangle(cornerRadius:7))
        Text("Pruning months · "+(b.southern ? "South":"North"))
        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:4)){
            ForEach(0..<12,id:\.self){ i in
                let m = shift(i,b.southern)
                Button{var item = p;if !item.times.insert(m).inserted {item.times.remove(m)};draft(item)}
                label:{Text(months[i]).frame(maxWidth:.infinity)}.buttonStyle(Press(selected:p.times.contains(m)))
            }
        }
        Text(p.clean.utf8.count > 4096 ? "Please shorten the plant name." : "Adjacent months share one checkmark.").font(.system(size:12))
        if confirming {
            Text("Remove this plant and its history?")
            HStack{Button("Keep"){confirming = false};Button("Remove"){var copy = b;copy.plants.removeAll{$0.id == p.id};copy.draft = nil;change(copy);confirming = false}}
        } else {
            HStack{
                Button("Save"){var copy = b;copy.put(p);change(copy);picking = false}.buttonStyle(Press(selected:true)).disabled(!p.valid).opacity(p.valid ? 1 : 0.5)
                Button("Cancel"){draft(nil)}
                if exists {Button("Delete"){confirming = true}}
            }
        }
    }
}
