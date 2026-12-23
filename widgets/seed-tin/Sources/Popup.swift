import SwiftUI
import DockMagicKit

struct Press: ButtonStyle {
    var color: Color = .cream
    var ink: Color = .pine
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:9,style:.continuous)
        configuration.label.font(.system(size:13,weight:.bold))
            .foregroundStyle(selected ? Color.cream:ink)
            .padding(.horizontal,10).frame(minHeight:30)
            .background(shape.fill(selected ? Color.pine:color)
                .shadow(color:.pine.opacity(0.19),radius:0,y:1.5))
            .overlay(shape.strokeBorder(Color.pine.opacity(0.25)))
            .brightness(configuration.isPressed ? -0.1:0)
            .contentShape(shape)
    }
}
struct Paper: View {
    var body: some View {
        LinearGradient(colors:[Color(0xfff8e2),Color(0xf4e3bc)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { g,size in
                    for i in 1...1900 {
                        let x=CGFloat(i*23771%7433)/7433*size.width
                        let y=CGFloat(i*i*719%7127)/7127*size.height
                        g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:CGFloat(i%3+1)*0.7,height:1)),with:.color(.rust.opacity(0.08)))
                    }
                }.allowsHitTesting(false)
            }
    }
}
extension View {
    func entry() -> some View {
        self.textFieldStyle(.plain).font(.system(size:14,weight:.medium)).foregroundStyle(Color.pine)
            .padding(.horizontal,10).frame(height:34)
            .background(Color.white.opacity(0.58),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(Color.pine.opacity(0.32)))
    }
}

struct TinPopup: View {
    let c: PopupContext
    @ObservedObject var model: TinModel
    @State private var search = ""
    @State private var month: Int?
    @State private var season: Season?
    @State private var monthOpen = false
    @State private var deleting: UUID?
    @State private var storage = false
    @State private var cropOpen = false
    @State private var yearOpen = false
    @State private var flickCount=0
    @State private var base = 0
    @FocusState private var searchFocus: Bool

    var tin: Inventory { model.tin }
    var matches: [Packet] {
        tin.packets.filter { p in p.matches(search,month:month) && (season == nil || tin.status(p,model.year)==season) }
    }
    var front: Packet? { matches.first(where:{$0.id==model.selected}) ?? matches.first }
    var index: Int { matches.firstIndex(where:{$0.id==front?.id}) ?? 0 }
    func advance(_ amount: Int) {
        let list=matches
        deleting=nil
        guard list.count>1 else { flickCount &+= 1; return }
        model.selected=list[(index+list.count+amount)%list.count].id
    }
    func reset() {
        month=nil
        season=nil
        search=""
        monthOpen=false
        deleting=nil
        yearOpen=false
        cropOpen=false
    }
    func start(_ packet:Packet?) {
        let p=packet ?? Packet(crop:"",variety:"",year:model.year)
        model.change { $0.draft=Draft(packet:p,life:tin.life(p.crop).map(String.init) ?? "",editing:packet != nil) }
        cropOpen=packet == nil
        monthOpen=false
        yearOpen=false
        deleting=nil
    }
    func action(_ label:String,_ icon:String, _ fn:@escaping ()->Void) -> some View {
        Button(action:fn) { Label(label,systemImage:icon) }
    }
    var header: some View {
        HStack {
            Text("Seed Tin").font(.system(size:29,weight:.bold,design:.serif))
            Spacer()
            if model.phase == .ready && tin.draft == nil && !storage {
                Button("Storage life"){ storage=true; monthOpen=false; deleting=nil }
                action("Add packet","plus"){ start(nil) }.buttonStyle(Press(selected:true)).keyboardShortcut("n")
            }
        }.frame(height:36)
    }
    var body: some View {
        VStack(spacing:10) {
            header
            if !model.warning.isEmpty {
                HStack { Text(model.warning).foregroundStyle(Color.rust); Spacer(); Button("Retry"){model.retry()} }.font(.system(size:12,weight:.bold))
            }
            if model.phase != .ready { placeholder }
            else if let d=tin.draft { editor(d) }
            else if storage { storagePage }
            else if tin.packets.isEmpty { placeholder }
            else { browse }
        }
        .buttonStyle(Press())
        .padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background(Paper())
        .foregroundStyle(Color.pine)
        .tint(.pine)
        .environment(\.colorScheme,.light)
        .environment(\.locale,Locale(identifier:"en_US"))
        .task { if !c.isPreview { await model.load() } }
        .onMoveCommand { direction in
            guard !searchFocus, !matches.isEmpty, !monthOpen, tin.draft == nil, !storage else { return }
            if direction == .right { advance(1) }
            if direction == .left { advance(-1) }
        }
        .onChange(of:search) { _,_ in deleting=nil }
        .onChange(of:month) { _,_ in deleting=nil }
        .onChange(of:c.isKey){ _,v in if v && !c.isPreview { model.updateYear() } }
    }
    var placeholder: some View {
        VStack(spacing:12) {
            Spacer()
            TinScene(items:[],tin:tin,year:model.year,selected:nil).frame(width:310,height:234)
            if model.phase == .failed {
                Text("Couldn’t open the tin").font(.title2.bold())
                Text("Your saved packets have been left untouched.")
                Button("Try again"){model.retry()}.buttonStyle(Press(selected:true))
            } else if model.phase == .loading {
                Text("Opening the tin").font(.title2.bold())
                Text("Reading your packets on this Mac.")
            } else {
                Text("Your tin is empty").font(.system(size:23,weight:.bold,design:.serif))
                Text("Add a packet to see when to use it or test it first.")
                Button("Add your first packet"){start(nil)}.buttonStyle(Press(selected:true))
            }
            Spacer()
        }.font(.system(size:14,weight:.medium)).frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    var browse: some View {
        VStack(spacing:9) {
            HStack {
                HStack {
                    Image(systemName:"magnifyingglass")
                    TextField("Crop, variety or year",text:$search).focused($searchFocus)
                    if !search.isEmpty {
                        Button {search=""} label:{Image(systemName:"xmark.circle.fill")}.buttonStyle(.plain).accessibilityLabel("Clear search")
                    }
                }.entry()
                Button {monthOpen.toggle()} label:{
                    HStack {
                        Text(month.map { "Sow in " + Crops.months[$0-1] } ?? "Any month")
                        Image(systemName:monthOpen ? "chevron.up":"chevron.down")
                    }.frame(width:105)
                }.buttonStyle(Press(selected:month != nil || monthOpen))
            }
            if monthOpen {
                monthGrid(chosen:{month==$0}) { i in month=i; monthOpen=false }
                HStack {
                    Button("Any month"){month=nil;monthOpen=false}
                    Spacer()
                    Button("Close"){monthOpen=false}
                }
            }
            HStack(spacing:6) {
                filter(nil,"All \(tin.packets.count)")
                filter(.due,"\(tin.count(.due,model.year)) to use this year")
                filter(.test,"\(tin.count(.test,model.year)) to test")
                filter(.fresh,"\(tin.count(.fresh,model.year)) fresh")
            }
            if let p=front {
                ZStack {
                    TinScene(items:matches,tin:tin,year:model.year,selected:p.id,flickCount:flickCount,previewTip:c.isPreview && c.previewExample=="Mid-flick")
                        .padding(.horizontal,50)
                        .contentShape(Rectangle())
                        .onTapGesture { advance(1) }
                        .gesture(DragGesture(minimumDistance:12).onEnded { drag in
                            let d=drag.translation
                            let distance=abs(d.width)>abs(d.height) ? -d.width:d.height
                            if abs(distance)>18 { advance(distance>0 ? 1:-1) }
                        })
                    if matches.count>1 {
                        HStack {
                            arrow(-1)
                            Spacer()
                            arrow(1)
                        }.padding(.horizontal,4)
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
                if !monthOpen {
                    Text("Packet \(index+1) of \(matches.count)" + (matches.count<tin.packets.count ? " shown":""))
                        .font(.system(size:12,weight:.semibold))
                    details(p)
                }
            } else {
                TinScene(items:[],tin:tin,year:model.year,selected:nil).frame(maxHeight:215)
                Text("No matching packets").font(.system(size:21,weight:.bold,design:.serif))
                Button("Clear search and filters"){reset()}.buttonStyle(Press(selected:true))
                Spacer()
            }
        }
    }
    func filter(_ s:Season?,_ label:String) -> some View {
        Button { season=season==s ? nil:s; deleting=nil } label:{
            Text(label).lineLimit(1).minimumScaleFactor(0.84).frame(maxWidth:s == .due ? .infinity:nil)
        }.buttonStyle(Press(ink:s == .due ? .rust:.pine,selected:season==s))
    }
    func arrow(_ sign:Int) -> some View {
        Button { advance(sign) } label:{
            Image(systemName:sign>0 ? "chevron.right":"chevron.left").font(.system(size:17,weight:.bold))
                .frame(width:40,height:40).foregroundStyle(Color.cream)
                .background(Circle().fill(Color.pine).shadow(color:.pine.opacity(0.3),radius:1,y:2))
                .overlay(Circle().inset(by:3).strokeBorder(Color.cream.opacity(0.5)))
        }.buttonStyle(.plain)
            .accessibilityLabel(sign>0 ? "Next packet":"Previous packet")
    }
    func details(_ p:Packet) -> some View {
        let state=tin.status(p,model.year)
        let name=p.variety.isEmpty ? p.crop : "\(p.crop) · \(p.variety)"
        return VStack(alignment:.leading,spacing:6) {
            HStack {
                Text(name).font(.system(size:20,weight:.bold,design:.serif)).lineLimit(1).help(name)
                Spacer()
                Text(state.rawValue).font(.system(size:13,weight:.bold)).foregroundStyle(Color.cream)
                    .padding(.horizontal,9).padding(.vertical,5).background(state == .due ? Color.rust:state == .fresh ? .pine:Color(0x76364d),in:Capsule()).fixedSize()
            }
            Text("Bought \(String(p.year))  ·  \(p.year == model.year ? "This year" : Crops.years(p.age(model.year)) + " old")  ·  Storage life \(Crops.years(tin.life(p.crop) ?? 1))")
            HStack {
                Text("Sow").bold()
                Text(p.calendarLabel).lineLimit(1).minimumScaleFactor(0.8)
            }
            Divider()
            HStack {
                if deleting==p.id {
                    Text("Remove this packet?").bold()
                    Spacer()
                    Button("Keep"){deleting=nil}
                    Button("Remove"){
                        model.change { $0.remove(p.id) }
                        model.selected=matches.first?.id
                        deleting=nil
                    }.buttonStyle(Press(color:.rust,ink:.cream))
                } else {
                    HStack(spacing:3) {
                        ForEach(0..<5,id:\.self){i in
                            Ellipse().fill(i<=p.level ? Color.pine:Color(0xd9c99f)).frame(width:8,height:12).rotationEffect(.degrees(35))
                        }
                    }
                    Text(p.fullness).bold()
                    Spacer()
                    Button("Remove"){deleting=p.id}.buttonStyle(Press(ink:.rust))
                    action("Edit","pencil"){start(p)}
                }
            }
        }.font(.system(size:13,weight:.medium))
            .padding(12).background(Color(0xfff8df),in:RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(Color(0xb89a63)))
    }

    func monthGrid(chosen:@escaping(Int)->Bool, toggle:@escaping(Int)->Void) -> some View {
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:6),spacing:6) {
            ForEach(1...12,id:\.self) { n in
                Button {toggle(n)} label:{ Text(Crops.months[n-1]).frame(maxWidth:.infinity) }
                    .buttonStyle(Press(selected:chosen(n)))
            }
        }
    }

    func field<T>(_ path: WritableKeyPath<Draft,T>, _ d:Draft) -> Binding<T> {
        Binding(get:{(model.tin.draft ?? d)[keyPath:path]},set:{ value in
            model.change { $0.draft?[keyPath:path] = value }
        })
    }
    func setCrop(_ s:String) {
        model.change {
            let old=$0.draft?.packet.crop ?? ""
            let life=$0.life(s).map(String.init)
            $0.draft?.packet.crop=s
            if Crops.key(old) != Crops.key(s) { $0.draft?.life=life ?? "" }
        }
    }
    func editor(_ d:Draft) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(d.editing ? "Edit packet":"New packet").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Button("Cancel"){model.change{$0.draft=nil}}
                Button(d.editing ? "Save changes":"Add packet"){
                    model.updateYear()
                    guard d.error(model.year)==nil else {return}
                    model.change { _=$0.apply(d,year:model.year) }
                    model.selected=d.packet.id
                    reset()
                }.buttonStyle(Press(selected:true)).disabled(d.error(model.year) != nil).opacity(d.error(model.year)==nil ? 1:0.5)
                .keyboardShortcut(.return,modifiers:.command)
            }
            ScrollView {
                VStack(alignment:.leading,spacing:9) {
                    HStack {
                        VStack(alignment:.leading,spacing:4) {
                            Text("Crop")
                            HStack {
                                TextField("Choose or type",text:Binding(get:{ d.packet.crop },set:setCrop))
                                    
                                Button {cropOpen.toggle();yearOpen=false} label:{
                                    Image(systemName:cropOpen ? "chevron.up":"chevron.down").frame(width:22,height:24)
                                }.buttonStyle(.plain).accessibilityLabel("Choose crop")
                            }.entry()
                        }
                        VStack(alignment:.leading,spacing:4) {
                            Text("Variety")
                            TextField("Optional",text:field(\.packet.variety,d)).entry()
                        }
                    }
                    if cropOpen {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:4),spacing:5) {
                            ForEach(Crops.table.map(\.0),id:\.self) { crop in
                                Button {setCrop(crop);cropOpen=false} label:{
                                    Text(crop).frame(maxWidth:.infinity)
                                }.buttonStyle(Press(selected:Crops.key(crop)==Crops.key(d.packet.crop)))
                            }
                        }
                    }
                    HStack(spacing:12) {
                        Text("Bought")
                        Button {
                            yearOpen.toggle()
                            cropOpen=false
                            base=max(1000,min(model.year-11,max(1000,d.packet.year)-5))
                        } label:{ HStack {Text(String(d.packet.year)); Image(systemName:"chevron.down")} }
                        Spacer()
                        Text("Storage life")
                        TextField("Years",text:field(\.life,d)).entry().frame(width:66)
                        Text(Crops.parseLife(d.life)==1 ? "year":"years")
                    }
                    if yearOpen {
                        HStack {
                            Button("Earlier"){base=max(1000,base-12)}.disabled(base<=1000)
                            Spacer()
                            Button("This year"){model.change{$0.draft?.packet.year=model.year};yearOpen=false}
                            Spacer()
                            Button("Later"){base=min(model.year-11,base+12)}.disabled(base>=model.year-11)
                        }
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:6),spacing:6) {
                            ForEach(base..<(base+12),id:\.self) { y in
                                Button(String(y)){model.change{$0.draft?.packet.year=y};yearOpen=false}
                                    .buttonStyle(Press(selected:d.packet.year==y))
                            }
                        }
                    }
                    Text("Storage life applies to all packets of this crop.").font(.system(size:12,weight:.medium))
                    Divider()
                    Text("How full?")
                    HStack(spacing:5) {
                        ForEach(Crops.levels.indices,id:\.self){ i in
                            Button {model.change{$0.draft?.packet.level=i}} label:{
                                Text(Crops.levels[i]).frame(maxWidth:.infinity)
                            }.buttonStyle(Press(selected:d.packet.level==i))
                        }
                    }
                    HStack {
                        Text("Sowing months")
                        Spacer()
                        Button(d.packet.months.count==12 ? "Clear":"All year"){
                            model.change{$0.draft?.packet.months=d.packet.months.count==12 ? []:Set(1...12)}
                        }
                    }
                    monthGrid(chosen:d.packet.months.contains) { i in
                        model.change {
                            if d.packet.months.contains(i) { $0.draft?.packet.months.remove(i) }
                            else { $0.draft?.packet.months.insert(i) }
                        }
                    }
                }.padding(.vertical,3)
            }
            if let error=d.error(model.year) {
                Text(error).foregroundStyle(Color.rust).font(.system(size:13,weight:.semibold))
            }
        }.font(.system(size:13,weight:.bold))
    }
    var storagePage: some View {
        let defaults=Crops.table.map(\.0)
        let extra=Set(tin.lives.keys).subtracting(defaults.map(Crops.key)).sorted()
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                Text("Storage life").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Button("Done"){storage=false}.buttonStyle(Press(selected:true))
            }
            Text("Changes apply to every packet of that crop. At this age, use the seeds this year. Test older seeds first.").font(.system(size:13))
            ScrollView {
                VStack(spacing:6) {
                    ForEach(defaults+extra,id:\.self) { s in
                        let n=tin.life(s) ?? 1
                        HStack {
                            Text(s.capitalized).bold().lineLimit(1).help(s)
                            Spacer()
                            if let standard=Crops.standard(s),standard != n {
                                Button("Reset"){model.change { $0.lives.removeValue(forKey:Crops.key(s)) }}
                            }
                            Button("−"){model.change{$0.lives[Crops.key(s)]=max(1,n-1)}}.disabled(n<=1).accessibilityLabel("Shorten \(s) storage life")
                            Text(Crops.years(n)).monospacedDigit().frame(width:76)
                            Button("+"){model.change{$0.lives[Crops.key(s)]=min(100,n+1)}}.disabled(n>=100).accessibilityLabel("Extend \(s) storage life")
                        }.padding(.horizontal,8).padding(.vertical,4).background(Color.cream.opacity(0.75),in:RoundedRectangle(cornerRadius:9))
                    }
                }
            }
        }
    }
}
