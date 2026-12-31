import SwiftUI
import DockMagicKit

struct WashButton: ButtonStyle {
    var primary = false
    var danger = false
    func makeBody(configuration: Configuration) -> some View {
        let colour = danger ? Color(0xFFA282) : Color.mint
        let shape = RoundedRectangle(cornerRadius:8,style:.continuous)
        configuration.label.font(.system(size:12,weight:.semibold))
            .foregroundStyle(primary ? Color.ink : colour)
            .padding(.horizontal,10).frame(minHeight:28)
            .background(shape.fill(primary ? colour : colour.opacity(configuration.isPressed ? 0.26 : 0.10)))
            .overlay(shape.strokeBorder(colour.opacity(0.25)))
            .opacity(configuration.isPressed ? 0.75 : 1)
            .contentShape(shape)
    }
}

private struct Field: View {
    var label: String
    @Binding var text: String
    var unit = ""
    var hint = ""
    var big = false
    @FocusState private var focus: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:4) {
            if !label.isEmpty { Text(label).font(.system(size:11,weight:.medium)).foregroundStyle(Color.mist) }
            HStack(spacing:3) {
                TextField("",text:$text,prompt:Text(hint).foregroundColor(.mist.opacity(0.68)))
                    .textFieldStyle(.plain).focused($focus)
                    .font(.system(size:big ? 18 : 13,weight:.semibold,design:.rounded))
                    .foregroundStyle(Color.linen).accessibilityLabel(label.isEmpty ? hint : label)
                if !unit.isEmpty { Text(unit).font(.system(size:11,weight:.medium)).foregroundStyle(Color.mist).fixedSize() }
            }.padding(.horizontal,8).frame(height:big ? 36 : 29)
                .background(Color.well,in:RoundedRectangle(cornerRadius:7))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(focus ? Color.mint : .white.opacity(0.12)))
                .contentShape(Rectangle()).onTapGesture { focus = true }
        }.frame(minWidth:0,maxWidth:.infinity)
    }
}

private struct GridPaper: View {
    var body: some View {
        ZStack {
            RadialGradient(colors:[Color(0x30525A),Color(0x152C34)],center:.center,startRadius:8,endRadius:200)
            Canvas { context,size in
                var lines = Path()
                for i in -30...30 {
                    let y = CGFloat(i)*23
                    for k: CGFloat in [-0.43,0.43] {
                        lines.move(to:CGPoint(x:0,y:y))
                        lines.addLine(to:CGPoint(x:size.width,y:y+k*size.width))
                    }
                }
                context.stroke(lines,with:.color(.white.opacity(0.055)),lineWidth:0.75)
            }
        }
    }
}

private enum Removal: Identifiable {
    case room(Room), opening(Opening), tin(Tin)
    var id: UUID {
        switch self {
        case .room(let r): return r.id
        case .opening(let o): return o.id
        case .tin(let t): return t.id
        }
    }
    var label: String {
        switch self {
        case .room(let r): return "Delete “\(r.title)” and its paint details?"
        case .opening(let o): return "Remove this \(o.label.lowercased())?"
        case .tin(let t): return t.size.clean.isEmpty ? "Remove this tin size?" : "Remove the \(t.size.clean) L tin size?"
        }
    }
}

struct PaintPopup: View {
    let c: PopupContext
    @ObservedObject private var store = PaintStore.shared
    @State private var removal: Removal?
    @State private var showRooms = false
    @State private var editHex = false
    @State private var day = Date()
    private var d: Display { c.isPreview ? .preview(c.previewState,c.previewExample) : store.value }
    private let shades = ["#E8DCC4","#E9B457","#E78B70","#BE6275","#9AAE72","#58BBAA","#5493B9","#8584C8","#42546A"]
    private var rule: some View { Rectangle().fill(Color.white.opacity(0.1)).frame(height:1) }

    var body: some View {
        let snapshot = d
        ZStack {
            Color.ink
            if let room = snapshot.room {
                VStack(spacing:12) {
                    HStack(spacing:10) {
                        wordmark
                        Spacer()
                        Button { showRooms = true; day = Date() } label: {
                            Label("Rooms (\(snapshot.book.rooms.count))",systemImage:"square.stack.3d.up")
                        }.buttonStyle(WashButton())
                        addRoom
                    }
                    HStack(alignment:.top,spacing:14) {
                        summary(room,snapshot).frame(width:302)
                        editor(room)
                    }.id(room.id)
                }.padding(16)
                if showRooms { library(snapshot) }
                if let removal { confirm(removal) }
            } else { welcome(snapshot) }
            if let problem = snapshot.savingIssue {
                VStack {
                    HStack {
                        Text(problem).font(.system(size:13,weight:.medium))
                        if problem.contains("Try again") { Button("Retry") { store.flush() }.buttonStyle(WashButton()) }
                    }.padding(10).background(Color(0x713B35),in:RoundedRectangle(cornerRadius:10))
                    Spacer()
                }.padding(10)
            }
        }.foregroundStyle(Color.linen).tint(Color.mint)
            .task { if !c.isPreview { await store.load() } }
            .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in day = Date() }
    }
    private var wordmark: some View {
        HStack(spacing:8) {
            PaintCan(paint:.mint).frame(width:34,height:34)
            Text("Paint Tins").font(.system(size:21,weight:.bold,design:.rounded))
        }
    }
    private var addRoom: some View {
        Button { store.update { $0.add(Room(modified:Date())) }; showRooms = false; editHex = false } label: {
            Label("Add room",systemImage:"plus")
        }.buttonStyle(WashButton(primary:true))
    }
    private func welcome(_ state: Display) -> some View {
        ZStack {
            GridPaper()
            VStack(spacing:12) {
                wordmark
                RoomScene(display:state).frame(width:335,height:300)
                Group {
                    if state.phase == .loading {
                        Text("Opening your rooms")
                    } else if state.phase == .failed {
                        Text("Can’t open your rooms")
                    } else {
                        Text("How much paint will you need?")
                    }
                }.font(.system(size:23,weight:.bold,design:.rounded))
                Text(state.phase == .failed ? "Your saved plans are untouched. Try reading them again." :
                        state.phase == .loading ? "Reading the plans saved on this Mac." : "Add your first room to measure the walls and choose tins.")
                    .font(.system(size:14)).foregroundStyle(Color.mist)
                if state.phase == .ready { addRoom.padding(.top,5) }
                if state.phase == .failed {
                    Button("Try again") { Task { await store.load() } }.buttonStyle(WashButton(primary:true))
                }
            }
        }
    }
    private func binding(_ key: WritableKeyPath<Room,String>) -> Binding<String> {
        Binding(get:{ d.room?[keyPath:key] ?? "" },set:{ text in
            store.edit { room in
                room[keyPath:key] = text
                if key == \.code, PaintMath.rgb(text) != nil { room.shade = text.clean.uppercased(); room.hexDraft = nil }
            }
        })
    }

    private func summary(_ room: Room,_ state: Display) -> some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Field(label:"",text:binding(\.name),hint:"Name your room",big:true)
                Button { removal = .room(room) } label: { Image(systemName:"trash") }
                    .buttonStyle(WashButton(danger:true)).accessibilityLabel("Delete room")
            }.padding(.horizontal,12).padding(.vertical,14)
            ZStack(alignment:.bottomTrailing) {
                RoomScene(display:state,previewStroke:c.previewExample == "Painting")
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                let entries = room.enteredOpenings
                let more = entries.count - min(4,entries.filter(\.isDoor).count) - min(4,entries.filter { !$0.isDoor }.count)
                if more > 0 {
                    Text("+\(more) " + (more == 1 ? "opening" : "openings")).font(.system(size:11,weight:.semibold))
                        .padding(5).background(Color.well,in:Capsule()).padding(6)
                }
            }.padding(.horizontal,8).padding(.bottom,6)
            VStack(alignment:.leading,spacing:10) {
                if let q = state.quote {
                    HStack(alignment:.bottom) {
                        stat("Paint needed",q.litres,main:true)
                        Spacer()
                        stat("Paintable area",q.area)
                    }
                    rule
                    HStack(spacing:5) {
                        Text("Buy \(q.countLabel)").font(.system(size:15,weight:.semibold))
                        Spacer()
                        Text(PaintMath.volume(q.bought-q.neededML) + " left").foregroundStyle(Color.mist)
                            .font(.system(size:12,weight:.medium))
                    }
                    let columns = min(q.mix.count, q.mix.contains { $0.title.count > 9 } ? 2 : 3)
                    ScrollView {
                        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:max(1,columns)),spacing:6) {
                            ForEach(q.mix,id:\.ml) { pack in
                                HStack(spacing:2) {
                                    let width = min(31,16+sqrt(CGFloat(pack.ml)/1000)*6)
                                    PaintCan(paint:Color(room.paint)).frame(width:width,height:width)
                                    Text(pack.title).font(.system(size:13,weight:.semibold)).lineLimit(1).minimumScaleFactor(0.78)
                                }.padding(.horizontal,3).frame(maxWidth:.infinity,minHeight:42).background(Color.well,in:RoundedRectangle(cornerRadius:8))
                            }
                        }
                    }.frame(height:q.mix.count > columns ? 92 : 44)
                } else {
                    HStack(spacing:8) {
                        Image(systemName:"ruler").foregroundStyle(Color.mint)
                        Text("Room estimate").font(.system(size:18,weight:.bold,design:.rounded))
                    }
                    Text(state.issue ?? "Enter your measurements.").font(.system(size:14,weight:.medium)).foregroundStyle(Color.mist).fixedSize(horizontal:false,vertical:true)
                    rule
                    Text("The estimate includes your coats and spare. Changes save automatically.").font(.system(size:12)).foregroundStyle(Color.mist).fixedSize(horizontal:false,vertical:true)
                }
            }.padding(16).frame(maxWidth:.infinity,minHeight:188,alignment:.leading)
                .background(Color.slate)
        }.background(GridPaper()).clipShape(RoundedRectangle(cornerRadius:16))
            .overlay(RoundedRectangle(cornerRadius:16).strokeBorder(.white.opacity(0.1)))
    }
    private func stat(_ label: String,_ value: String,main: Bool = false) -> some View {
        VStack(alignment:.leading,spacing:2) {
            Text(label).font(.system(size:12,weight:.medium)).foregroundStyle(Color.mist)
            Text(value).font(.system(size:main ? 32 : 18,weight:.bold,design:.rounded)).monospacedDigit()
                .foregroundStyle(main ? Color.mint : .linen).lineLimit(1).minimumScaleFactor(0.65)
        }
    }
    private func heading(_ title: String) -> some View {
        Text(title).font(.system(size:15,weight:.bold,design:.rounded))
    }
    private func editor(_ r: Room) -> some View {
        ScrollView {
            VStack(alignment:.leading,spacing:8) {
                colours(r)
                rule
                dimensions(r)
                rule
                cutouts(r)
                rule
                heading("Paint settings")
                HStack(spacing:8) {
                    Field(label:"Coats",text:binding(\.coats))
                    Field(label:"Coverage",text:binding(\.coverage),unit:"m²/L").frame(width:108)
                    Field(label:"Spare",text:binding(\.spare),unit:"%")
                }
                rule
                HStack {
                    heading("Tin sizes")
                    Spacer()
                    if r.tins.count < 24 {
                        Button("+ Size") { store.edit { $0.tins.append(Tin(size:"")) } }.buttonStyle(WashButton())
                    } else { Text("24 sizes maximum").font(.caption) }
                }
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:6),count:3),spacing:6) {
                    ForEach(r.tins) { tin in
                        HStack(spacing:2) {
                            Field(label:"",text:Binding(get:{ tin.size },set:{ text in
                                store.edit { room in
                                    if let i = room.tins.firstIndex(where:{ $0.id == tin.id }) { room.tins[i].size = text }
                                }
                            }),unit:"L",hint:"Size")
                            removeButton(.tin(tin))
                        }
                    }
                }
            }.padding(14)
        }.background(Color.slate,in:RoundedRectangle(cornerRadius:16))
    }
    private func colours(_ r: Room) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                heading("Wall colour")
                Spacer()
                Button { editHex.toggle() } label: {
                    HStack(spacing:5) {
                        Circle().fill(Color(r.paint)).frame(width:13,height:13)
                        Text(editHex ? "Done" : String(format:"#%06X",r.paint))
                        Image(systemName:"pencil")
                    }
                }.buttonStyle(WashButton())
            }
            if editHex {
                Field(label:"Preview colour · # followed by six hex digits",text:Binding(get:{ r.hexDraft ?? r.shade },set:{ text in store.edit {
                    $0.hexDraft = text
                    if PaintMath.rgb(text) != nil { $0.shade = text.clean.uppercased() }
                } }),hint:"#A2AEAC")
                if PaintMath.rgb(r.hexDraft ?? r.shade) == nil {
                    Text("Use six digits from 0–9 or A–F after #.").font(.caption).foregroundStyle(Color.linen)
                }
            }
            HStack(spacing:0) {
                ForEach(shades,id:\.self) { shade in
                    Button { store.edit { $0.shade = shade; $0.hexDraft = nil }; editHex = false } label: {
                        Circle().fill(Color(PaintMath.rgb(shade) ?? 0))
                            .overlay(Circle().strokeBorder(.white.opacity(0.18)))
                            .frame(width:23,height:23)
                            .overlay(Circle().strokeBorder(r.paint == PaintMath.rgb(shade) ? Color.linen : .clear,lineWidth:2).frame(width:29,height:29))
                            .frame(maxWidth:.infinity,minHeight:30)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Preview " + shade)
                }
            }
            HStack(spacing:8) {
                Field(label:"Colour name",text:binding(\.colour),hint:"Paint name")
                Field(label:"Colour code",text:binding(\.code),hint:"Tin code").frame(width:108)
            }
        }
    }
    private func dimensions(_ r: Room) -> some View {
        VStack(alignment:.leading,spacing:8) {
            HStack {
                heading("Measurements")
                Spacer()
                Button(r.customWalls == nil ? "Individual walls" : "Rectangle") {
                    store.edit { $0.toggleWallMode() }
                }.buttonStyle(WashButton())
            }
            HStack(spacing:8) {
                if r.customWalls == nil {
                    Field(label:"Length",text:binding(\.length),unit:"m")
                    Field(label:"Width",text:binding(\.width),unit:"m")
                } else {
                    Field(label:"Wall lengths · use spaces",text:Binding(get:{r.customWalls ?? ""},set:{ v in store.edit { $0.editWallList(v) } }),unit:"m").frame(width:183)
                }
                Field(label:"Height",text:binding(\.height),unit:"m")
            }
            HStack {
                Button { store.edit { $0.ceiling.toggle() } } label: {
                    HStack(spacing:8) {
                        ZStack {
                            Capsule().fill(r.ceiling ? Color.mint : Color.well).frame(width:32,height:19)
                            Circle().fill(r.ceiling ? Color.ink : .mist).frame(width:13,height:13).offset(x:r.ceiling ? 6 : -6)
                        }
                        Text("Paint ceiling").font(.system(size:13,weight:.medium))
                    }.frame(minHeight:22).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityValue(r.ceiling ? "On" : "Off")
                Spacer()
                if r.ceiling && r.customWalls != nil {
                    Field(label:"",text:Binding(get:{r.ceilingArea ?? ""},set:{ v in store.edit { $0.ceilingArea = v } }),unit:"m²",hint:"Ceiling area")
                }
            }
        }
    }
    private func removeButton(_ item: Removal) -> some View {
        Button { removal = item } label: {
            Image(systemName:"xmark").font(.system(size:10,weight:.bold)).foregroundStyle(Color.mist)
                .frame(width:20,height:24).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel(item.label)
    }
    private func cutouts(_ r: Room) -> some View {
        VStack(spacing:6) {
            HStack {
                heading("Subtract")
                Spacer()
                ForEach([true,false],id:\.self) { door in
                    Button(door ? "+ Door" : "+ Window") {
                        store.edit { $0.openings.append(Opening(isDoor:door)) }
                    }.buttonStyle(WashButton())
                }
            }
            ForEach(r.openings) { o in
                HStack(spacing:6) {
                    Text(o.label).font(.system(size:12,weight:.medium)).frame(width:52,alignment:.leading)
                    Field(label:"",text:opening(o,\.width),unit:"m",hint:"Width")
                    Text("×").foregroundStyle(Color.mist)
                    Field(label:"",text:opening(o,\.height),unit:"m",hint:"Height")
                    removeButton(.opening(o))
                }
            }
        }
    }
    private func opening(_ o: Opening,_ key: WritableKeyPath<Opening,String>) -> Binding<String> {
        Binding(get:{o[keyPath:key]},set:{ v in store.edit { room in
            if let i = room.openings.firstIndex(where:{ $0.id == o.id }) { room.openings[i][keyPath:key] = v }
        } })
    }
    private func library(_ state: Display) -> some View {
        ZStack {
            Color.black.opacity(0.6).onTapGesture { showRooms = false }
            VStack(spacing:12) {
                HStack {
                    heading("Your rooms")
                    Spacer()
                    Button("Close") { showRooms = false }.buttonStyle(WashButton())
                }
                ScrollView {
                    VStack(spacing:6) {
                        ForEach(state.book.rooms) { room in
                            Button {
                                store.update { $0.selected = room.id }
                                showRooms = false; editHex = false
                            } label: {
                                HStack(spacing:12) {
                                    PaintCan(paint:Color(room.paint)).frame(width:36,height:36)
                                    VStack(alignment:.leading,spacing:3) {
                                        Text(state.book.label(room)).font(.system(size:14,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                                        Text([room.colour,room.code].filter { !$0.clean.isEmpty }.joined(separator:" · "))
                                            .font(.system(size:12)).foregroundStyle(Color.mist).lineLimit(1)
                                    }
                                    Spacer()
                                    Text(Rooms.edited(room.modified,now:day)).font(.caption).foregroundStyle(Color.mist).fixedSize()
                                    if room.id == state.room?.id { Image(systemName:"checkmark").foregroundStyle(Color.mint) }
                                }.padding(10).background(Color.well,in:RoundedRectangle(cornerRadius:10))
                            }.buttonStyle(.plain)
                        }
                    }
                }
            }.padding(16).frame(width:410,height:355).background(Color.slate,in:RoundedRectangle(cornerRadius:16))
        }
    }
    private func confirm(_ item: Removal) -> some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing:18) {
                heading(item.label).lineLimit(3).truncationMode(.middle)
                HStack {
                    Button("Cancel") { removal = nil }.buttonStyle(WashButton())
                    Button("Delete") {
                        switch item {
                        case .room(let r): store.update { $0.remove(r.id) }; editHex = false
                        case .opening(let o): store.edit { $0.openings.removeAll { $0.id == o.id } }
                        case .tin(let t): store.edit { $0.tins.removeAll { $0.id == t.id } }
                        }
                        removal = nil
                    }.buttonStyle(WashButton(primary:true,danger:true))
                }
            }.padding(24).frame(width:340).background(Color.slate,in:RoundedRectangle(cornerRadius:16))
        }
    }
}
