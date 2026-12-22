import SwiftUI
import DockMagicKit
import Combine

extension Station {
    var color: Color {
        switch self {
        case .queued: Color(rgb:0x465E73)
        case .doing: Color(rgb:0xA8470B)
        case .done: .pine
        }
    }
    var mark: String {
        switch self {
        case .queued: "tray.fill"
        case .doing: "gearshape.fill"
        case .done: "checkmark.circle.fill"
        }
    }
    var tint: Color {
        switch self {
        case .queued: Color(rgb:0xDFE7EB)
        case .doing: Color(rgb:0xFFE2BC)
        case .done: Color(rgb:0xD6ECE1)
        }
    }
}

private struct Lift {
    let parcel: Parcel
    var point: CGPoint
}

struct ConveyorTasksPopup: View {
    let c: PopupContext
    @ObservedObject private var model = LineModel.shared
    @FocusState private var entering: Bool
    @State private var lift: Lift?
    @State private var now = Date()
    @Environment(\.accessibilityReduceMotion) private var reduce
    private var display: Display { Display(model,c.isPreview,c.previewState,c.previewExample) }
    private var jam: Bool { c.isPreview ? c.previewExample == "Full" : model.jammed }

    var body: some View {
        let d = display
        VStack(spacing:12) {
            header(d)
            editor(d.board).disabled(d.phase != .ready)
            GeometryReader { geo in
                let size = geo.size
                let width = (size.width-16)/3
                let height = (size.height-34-42-8)/2
                VStack(spacing:0) {
                    HStack(spacing:8) {
                        ForEach(Station.allCases,id:\.self) { station in
                            lane(station,d,width,height,size)
                        }
                    }
                    Conveyor(shifts:model.shifts,jams:model.jams,resting:c.isPreview)
                        .frame(height:34)
                }
                .coordinateSpace(name:"line")
                .overlay {
                    if let lift {
                        parcel(lift.parcel,width,height,dragging:true)
                            .shadow(color:Color.ink.opacity(0.2),radius:5,y:3)
                            .rotationEffect(.degrees(reduce ? 0 : -3))
                            .position(x:max(width/2,min(size.width-width/2,lift.point.x)),
                                      y:max(height/2+6,min(size.height-height/2-6,lift.point.y)))
                            .allowsHitTesting(false)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .font(.system(size:14,weight:.medium,design:.rounded))
        .foregroundStyle(Color.ink)
        .buttonStyle(.plain)
        .background(Color.paper)
        .environment(\.colorScheme,.light)
        .onAppear { now = Date() }
        .onChange(of:model.shifts) { _,_ in now = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in now = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in now = Date() }
    }

    private func header(_ d: Display) -> some View {
        HStack(spacing:12) {
            LoaderArm().frame(width:90,height:66)
            VStack(alignment:.leading,spacing:4) {
                Text("Conveyor Tasks").font(.system(size:24,weight:.heavy,design:.rounded))
                Group {
                    if d.phase == .failed {
                        Button("Couldn’t load tasks. Retry") { Task { await model.load() } }
                            .foregroundStyle(Color.jam).underline()
                    } else if d.phase == .loading {
                        Text("Loading your parcels…")
                    } else if model.saveError {
                        Button("Changes not saved. Retry") { model.persist() }.foregroundStyle(Color.jam).underline()
                    } else if jam {
                        Text("Doing is full. Move a parcel out first.").foregroundStyle(Color.jam)
                    } else {
                        Text(d.board.parcels.isEmpty ? "Add a task to put a parcel on the belt." : "Drag parcels between stations.")
                    }
                }.font(.system(size:13,weight:.semibold,design:.rounded)).foregroundStyle(Color.sub)
            }
            Spacer(minLength:0)
            HStack(spacing:9) {
                Image(systemName:"box.truck.fill").font(.system(size:23))
                VStack(alignment:.leading,spacing:-1) {
                    Text(d.phase == .ready ? String(d.board.weekly(at:c.isPreview ? Date() : now)) : "–")
                        .font(.system(size:25,weight:.heavy,design:.rounded)).monospacedDigit()
                    Text("Shipped this week").font(.system(size:12,weight:.bold,design:.rounded))
                }
            }.foregroundStyle(Color.pine).padding(.horizontal,13).frame(height:56)
                .background(Station.done.tint,in:RoundedRectangle(cornerRadius:14))
        }.frame(height:66)
    }

    private func editor(_ b: Board) -> some View {
        let editing = b.editing != nil
        let value = editing ? b.rename : b.draft
        let empty = Board.title(value).isEmpty
        return HStack(spacing:6) {
            Image(systemName:editing ? "pencil" : "shippingbox").foregroundStyle(Color.sub).padding(.leading,8)
            TextField(editing ? "Parcel name" : "New task", text:Binding(get:{ value },set:{ text in
                model.change { state in
                    if editing { state.rename = String(text.prefix(96)) }
                    else { state.draft = String(text.prefix(96)) }
                }
            })).textFieldStyle(.plain).focused($entering).onSubmit { model.submit() }
            if editing {
                Button("Cancel") { model.change { $0.editing = nil; $0.rename = "" } }
                    .padding(.horizontal,8)
            } else {
                HStack(spacing:2) {
                    ForEach(ParcelSize.allCases,id:\.self) { size in
                        Button {
                            model.change { $0.size = size }
                        } label: {
                            Text(size.rawValue).font(.system(size:12,weight:.bold,design:.rounded))
                                .padding(.horizontal,10).frame(height:28)
                                .foregroundStyle(b.size == size ? .white : Color.sub)
                                .background(b.size == size ? Color.ink : .clear,in:RoundedRectangle(cornerRadius:7))
                                .contentShape(Rectangle())
                        }.accessibilityAddTraits(b.size == size ? .isSelected : [])
                    }
                }.padding(2).background(Color(rgb:0xF3EFE8),in:RoundedRectangle(cornerRadius:9))
            }
            Button {
                if empty { entering = true } else { model.submit() }
            } label: {
                HStack(spacing:5) {
                    Image(systemName:editing ? "checkmark" : "plus")
                    Text(editing ? "Save name" : "Add parcel")
                }.font(.system(size:13,weight:.heavy,design:.rounded))
                    .frame(width:112,height:34)
                    .background(Color.motor,in:RoundedRectangle(cornerRadius:9))
            }.keyboardShortcut("n",modifiers:.command)
        }.lineLimit(1).padding(5).frame(height:44)
            .background(.white,in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(entering ? Color.motor : Color.sub.opacity(0.32),lineWidth:1.5))
    }

    private func lane(_ s: Station,_ d: Display,_ width: CGFloat,_ height: CGFloat,_ span: CGSize) -> some View {
        let list = d.board.lane(s)
        let hot = lift.map { Station.target($0.point,in:span) == s && $0.parcel.station != s } ?? false
        let blocked = s == .doing && (jam || (hot && list.count == 2))
        let color = blocked ? Color.jam : s.color
        return VStack(spacing:0) {
            HStack(spacing:7) {
                Image(systemName:blocked ? "exclamationmark.triangle.fill" : s.mark)
                Text(s.rawValue).font(.system(size:16,weight:.heavy,design:.rounded))
                Spacer(minLength:0)
                Text(d.phase != .ready ? "–" : s == .doing ? "\(list.count) / 2" : String(list.count))
                    .font(.system(size:13,weight:.heavy,design:.rounded)).monospacedDigit()
                    .padding(.horizontal,8).frame(height:23).background(.white.opacity(0.8),in:Capsule())
            }.foregroundStyle(color).padding(.horizontal,12).frame(height:42)
                .background(blocked ? Color(rgb:0xFFD8C7) : s.tint)
            if list.isEmpty {
                emptyBay(s,d.phase,hot,height)
            } else {
                ScrollViewReader { reader in
                    ScrollView(.vertical) {
                        VStack(spacing:6) {
                            if s == .doing && list.count == 1 {
                                Text(hot ? "Drop here" : "1 spot open")
                                    .font(.system(size:13,weight:.bold,design:.rounded))
                                    .foregroundStyle(s.color)
                                    .frame(width:width-26,height:height-18)
                                    .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(s.color.opacity(0.4),style:StrokeStyle(lineWidth:1.5,dash:[6,5])))
                            }
                            ForEach(list.reversed()) { p in
                                parcel(p,width,height)
                                    .opacity(lift?.parcel.id == p.id ? 0.28 : 1)
                                    .contentShape(Rectangle())
                                    .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("line"))
                                        .onChanged { lift = Lift(parcel:p,point:$0.location) }
                                        .onEnded { value in
                                            lift = nil
                                            if let next = Station.target(value.location,in:span) { model.move(p.id,to:next) }
                                        })
                                    .frame(minHeight:height+1,alignment:.bottom)
                                    .id(p.id)
                            }
                        }.frame(width:width).frame(minHeight:span.height-76,alignment:.bottom)
                    }
                    .defaultScrollAnchor(.bottom)
                    .onChange(of:list.last?.id) { _,id in
                        if let id { reader.scrollTo(id,anchor:.top) }
                    }
                }
            }
        }
        .frame(width:width)
        .background(s.tint.opacity(hot ? 0.85 : 0.38))
        .clipShape(RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(color.opacity(hot || blocked ? 1 : 0.14),lineWidth:hot || blocked ? 2 : 1))
    }

    private func emptyBay(_ s: Station,_ phase: Phase,_ hot: Bool,_ height: CGFloat) -> some View {
        VStack(spacing:0) {
            Spacer(minLength:6)
            VStack(spacing:8) {
                Image(systemName: hot ? "arrow.down.circle.fill" : s == .done ? "checkmark.seal" : s == .doing ? "shippingbox" : "plus.circle")
                    .font(.system(size:26,weight:.medium))
                Text(phase == .loading ? "Loading" : phase == .failed ? "Unavailable" : hot ? "Drop here" :
                        s == .queued ? "Add a task" : s == .doing ? "Room for two" : "Nothing shipped")
                    .font(.system(size:13,weight:.bold,design:.rounded))
            }.foregroundStyle(s.color)
                .frame(maxWidth:.infinity).frame(height:height)
                .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(s.color.opacity(0.4),style:StrokeStyle(lineWidth:1.5,dash:[6,5])))
                .padding(12).contentShape(Rectangle())
                .onTapGesture { if s == .queued { entering = true } }
            Spacer(minLength:6)
        }.frame(maxHeight:.infinity)
    }

    private func parcel(_ p: Parcel,_ width: CGFloat,_ height: CGFloat,dragging: Bool = false) -> some View {
        let small = p.size == .small
        let large = p.size == .large
        let base = height - (small ? 10 : large ? 0 : 5)
        return VStack(alignment:.leading,spacing:0) {
            Text(verbatim:p.title)
                .font(.system(size:p.title.count > 24 ? 13 : 15,weight:.bold,design:.rounded))
                .lineLimit(dragging ? 2 : nil)
                .fixedSize(horizontal:false,vertical:true)
                .frame(maxWidth:.infinity,alignment:.leading)
                .frame(minHeight:base-55)
            HStack(spacing:6) {
                if p.station == .done {
                    Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.pine).font(.system(size:15))
                } else {
                    HStack(spacing:1.5) {
                        ForEach(0..<9) { i in
                            Rectangle().frame(width:[1,3,2,1,1,2,1,3,1][i],height:12)
                        }
                    }.foregroundStyle(Color.ink)
                }
                Text(p.size.rawValue).font(.system(size:12,weight:.bold,design:.rounded)).foregroundStyle(Color.sub)
                Spacer(minLength:0)
                actions(p)
            }.frame(height:22)
        }
        .padding(.horizontal,9).padding(.top,2).padding(.bottom,3)
        .background(Color(rgb:0xFFFCF5),in:RoundedRectangle(cornerRadius:5))
        .padding(.horizontal,10).padding(.top,18).padding(.bottom,10)
        .frame(width:width - (small ? 38 : large ? 14 : 26))
        .background(Cardboard())
        .help(p.title)
    }

    private func actions(_ p: Parcel) -> some View {
        Menu {
            ForEach(Station.allCases.filter { $0 != p.station },id:\.self) { station in
                Button("Move to \(station.rawValue)") { model.move(p.id,to:station) }
            }
            Menu("Size") {
                ForEach(ParcelSize.allCases,id:\.self) { size in
                    Button {
                        model.change(shift:true) { b in
                            if let i = b.parcels.firstIndex(where:{ $0.id == p.id }) { b.parcels[i].size = size }
                        }
                    } label: {
                        if p.size == size { Label(size.rawValue,systemImage:"checkmark") }
                        else { Text(size.rawValue) }
                    }
                }
            }
            Button("Rename") {
                model.change { $0.editing = p.id; $0.rename = p.title }
                entering = true
            }.disabled(model.board.editing != nil)
            Divider()
            Menu("Remove parcel") {
                Button("Delete task",role:.destructive) {
                    model.change(shift:true) { b in
                        b.parcels.removeAll { $0.id == p.id }
                        if b.editing == p.id { b.editing = nil; b.rename = "" }
                    }
                }
            }
        } label: {
            Image(systemName:"ellipsis").font(.system(size:14,weight:.bold))
                .frame(width:26,height:22).contentShape(Rectangle())
        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Options for \(p.title)")
    }
}
