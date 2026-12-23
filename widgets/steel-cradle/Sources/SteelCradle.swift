import DockMagicKit
import SwiftUI
import Combine

struct SteelCradle: DockWidget {
    let id = "steel-cradle"
    let name = "Steel Cradle"
    let symbol = "circle.grid.3x1.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let s = CGSize(width:400,height:436)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Face(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

struct Face:View {
    let c:TileContext
    @ObservedObject var model = CradleModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        let rig = Rig(size:c.size,length:c.isPreview ? 30 : model.prefs.length)
        let edge = c.isPressed ? Color.orange : c.isPopupOpen ? .cyan : c.isHovered ? .white : .clear
        let shape = RoundedRectangle(cornerRadius:min(10,c.size.height*0.14))
        ZStack(alignment:.bottom) {
            if c.isPreview {
                Studio(rig:rig,pose:rig.pull(rig.x(0),-rig.reach*0.91),finish:.mirror)
            } else if let s = model.swing, !reduce {
                DMAnimation(c,fps:30) { time in
                    let p = s.pose(ProcessInfo.processInfo.systemUptime)
                    Studio(rig:rig,pose:p,finish:model.prefs.finish)
                        .onChange(of:time,initial:true) { _,_ in model.tick(s,p) }
                }
            } else { Studio(rig:rig,pose:model.held,finish:model.prefs.finish) }
            if c.tier != .glyph {
                Color.clear.frame(height:c.size.height*0.57).tileDrag("balls",label:"Pull balls from either end")
            }
        }
        .clipShape(shape).overlay(shape.strokeBorder(edge,lineWidth:2))
        .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.08 : 0)
        .onReceive(DM.tileDrags) { event in
            guard !c.isPreview,event.widget=="steel-cradle",event.area=="balls" else { return }
            let dx = event.translation.width
            model.drag(rig,event.location.x-dx,dx,event.phase == .ended,reduce)
        }
        .onChange(of:reduce) { _,on in if on { model.stop() } }
        .task { if !c.isPreview { await model.load() } }
    }
}

struct Panel:View {
    let c:PopupContext
    @ObservedObject var model = CradleModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    func field<T>(_ key:WritableKeyPath<Settings,T>)->Binding<T> {
        Binding(get:{ (c.isPreview ? Settings() : model.prefs)[keyPath:key] },set:{ value in
            if key == \Settings.length || key == \Settings.loss { model.stop() }
            model.prefs[keyPath:key] = value
            model.save()
        })
    }
    func slider(_ title:String,_ value:Binding<Double>,_ range:ClosedRange<Double>,_ unit:String)->some View {
        HStack {
            Text(title).frame(width:92,alignment:.leading)
            Slider(value:value,in:range).accessibilityLabel(title)
            Text("\(Int(value.wrappedValue.rounded()))\(unit)").monospacedDigit().bold().frame(width:52,alignment:.trailing)
        }.frame(height:26)
    }
    var body:some View {
        let rig = Rig(size:CGSize(width:368,height:190),length:field(\.length).wrappedValue)
        VStack(spacing:12) {
            HStack {
                Text("Steel Cradle").font(.system(size:19,weight:.semibold))
                Spacer()
                Toggle("Click sound",isOn:field(\.sound)).toggleStyle(.switch).controlSize(.small).disabled(!model.ready && !c.isPreview)
            }
            Group {
                if c.isPreview { Studio(rig:rig,pose:rig.pull(rig.x(3),rig.reach*0.91),finish:.mirror) }
                else if let s = model.swing,!reduce {
                    DMAnimation(c,fps:30) { time in
                        let p = s.pose(ProcessInfo.processInfo.systemUptime)
                        Studio(rig:rig,pose:p,finish:model.prefs.finish)
                            .onChange(of:time,initial:true) { _,_ in model.tick(s,p) }
                    }
                } else { Studio(rig:rig,pose:model.held,finish:model.prefs.finish) }
            }
            .frame(width:368,height:190).clipShape(RoundedRectangle(cornerRadius:12))
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:1).onChanged { e in
                model.drag(rig,e.startLocation.x,e.translation.width,false,reduce)
            }.onEnded { e in
                model.drag(rig,e.startLocation.x,e.translation.width,true,reduce)
            })
            HStack {
                if !c.isPreview && !model.issue.isEmpty {
                    Text(model.issue)
                    Button("Retry") {
                        if model.issue == "Click unavailable." {
                            model.issue = ""
                            model.click(0.45)
                        } else if model.ready { model.save() }
                        else { Task { await model.load() } }
                    }
                } else {
                    Text(reduce ? "Reduce Motion is on. Balls settle on release." : "Pull one, two or three balls from either end and release.")
                }
            }.font(.system(size:12)).foregroundStyle(.secondary).frame(height:20)
            Divider()
            VStack(spacing:10) {
                slider("String length",field(\.length),20...40," cm")
                slider("Energy loss",field(\.loss),10...60,"%")
                HStack {
                    Text("Finish").frame(width:92,alignment:.leading)
                    ForEach(Finish.allCases,id:\.self) { f in
                        let selected = field(\.finish).wrappedValue == f
                        Button {
                            field(\.finish).wrappedValue = f
                        } label: {
                            HStack(spacing:5) {
                                Canvas { g,size in
                                    Metal.draw(g,at:CGPoint(x:11,y:11),diameter:21,finish:f)
                                }.frame(width:22,height:22)
                                Text(f.rawValue).font(.system(size:12,weight:.medium))
                            }
                            .frame(maxWidth:.infinity).frame(height:36)
                            .background(selected ? Color.blue.opacity(0.23) : Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:9))
                            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(selected ? Color(red:0.52,green:0.8,blue:1) : .white.opacity(0.09)))
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }.disabled(!model.ready && !c.isPreview)
        }
        .font(.system(size:14)).padding(16).frame(width:400,height:436)
        .background(Color(red:0.065,green:0.085,blue:0.115))
        .foregroundStyle(.white).tint(Color(red:0.44,green:0.76,blue:0.98))
        .task { if !c.isPreview { await model.load() } }
        .onChange(of:reduce) { _,on in if on { model.stop() } }
    }
}
