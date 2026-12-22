import SwiftUI
import DockMagicKit

struct MarbleWorksPopup: View {
    let c: PopupContext
    @ObservedObject var shop: Workshop
    @State private var selected: Int?
    @State private var tool: Part?
    @State private var ghost: Piece?
    @State private var moving: Int?
    @State private var start: CGPoint?
    @State private var hover: Part?
    @Environment(\.accessibilityReduceMotion) var reduced
    init(c: PopupContext) {
        self.c = c
        let preview = c.previewState == .loading ? "Loading" : c.previewState == .empty ? "Empty" : (c.previewExample ?? "")
        if c.isPreview && preview == "Selected" { _selected = State(initialValue:0) }
        shop = c.isPreview ? Workshop(preview:preview) : Workshop.shared
    }
    var plans: Plans { shop.plans }
    var parts: [Piece] { plans.parts }
    var empty: Bool { parts.isEmpty }
    var running: Bool { shop.session != nil }
    var canGo: Bool { shop.ready && parts.contains { $0.part == .marble } }
    var won: Bool { shop.session?.machine.won == true }
    var replay: Bool { won || shop.session?.machine.settled == true }
    var palette: [Part] { Part.allCases.filter { !plans.challenge || ($0 != .cup && $0 != .marble) } }
    var body: some View {
        VStack(spacing:12) {
            header.frame(height:40)
            VStack(spacing:8) {
                board.frame(width:640,height:380)
                status.frame(height:32)
                if running { playback.frame(height:68) }
                else { tray.frame(height:68) }
            }
            .coordinateSpace(name:"workbench")
        }
        .padding(16)
        .foregroundStyle(Color.ice)
        .font(.system(size:13,weight:.medium,design:.rounded))
        .buttonStyle(.plain)
        .background(LinearGradient(colors:[Color.ink(0x142743),.ink(0x0b162a)],startPoint:.top,endPoint:.bottom))
        .onDisappear { shop.pause() }
    }

    func clearSelection() {
        selected = nil; tool = nil; ghost = nil; moving = nil; start = nil
    }
    func change(_ index: Int) {
        shop.editMode()
        clearSelection()
        shop.history = []
        shop.plans.index = index
        shop.save()
    }
    func control(_ label: String, _ icon: String, active: Bool = true, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName:icon).font(.system(size:15,weight:.semibold))
                .frame(width:34,height:34)
                .background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:9))
                .contentShape(Rectangle())
        }.help(label).accessibilityLabel(label).opacity(active ? 1 : 0.38).disabled(!active)
    }

    var header: some View {
        HStack(spacing:8) {
            Canvas { g,_ in
                g.line([V(3,19),V(23,25),V(31,19)],.aqua,3.4)
                g.ball(V(14,11),8.4)
            }.frame(width:34,height:32)
            Text("Marble Works").font(.system(size:22,weight:.bold,design:.rounded))
            boardMenu.padding(.leading,6)
            Spacer(minLength:2)
            control(shop.plans.sound ? "Mute clacks" : "Enable clacks",plans.sound ? "speaker.wave.2.fill" : "speaker.slash.fill",active:shop.ready) {
                shop.plans.sound.toggle()
                shop.session?.stop()
                shop.save()
            }
            if !running {
                control("Undo","arrow.uturn.backward",active:!shop.history.isEmpty) {
                    clearSelection()
                    if let old = shop.history.popLast() { shop.plans.parts = old; shop.save() }
                }.keyboardShortcut("z",modifiers:.command)
                control("Reset board","arrow.counterclockwise",active:shop.ready && parts != Plans.initial(plans.index)) {
                    clearSelection()
                    shop.edit(Plans.initial(plans.index))
                }
            }
            Button {
                clearSelection()
                if reduced && running && !replay { step() }
                else if shop.playing { shop.pause() }
                else { shop.go() }
            } label: {
                HStack(spacing:7) {
                    Image(systemName:reduced && running && !replay ? "forward.frame.fill" : shop.playing ? "pause.fill" : "play.fill").font(.system(size:13,weight:.bold))
                    Text(reduced && running && !replay ? "Step" : shop.playing ? "Pause" : replay ? "Replay" : running ? "Resume" : "Go")
                        .font(.system(size:16,weight:.bold,design:.rounded))
                }
                .foregroundStyle(Color.ink(0x261909))
                .frame(width:running ? 112 : 88,height:36)
                .background(LinearGradient(colors:[Color.ink(0xffc168),.ink(0xff9634)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:10))
            }.disabled(!canGo).opacity(canGo ? 1 : 0.45).keyboardShortcut(.space,modifiers:[])
        }
    }

    func step() {
        shop.pause()
        shop.session?.machine.advance(0.1)
        shop.returns = shop.session?.machine.deliveries ?? 0
        shop.finish()
    }
    var boardMenu: some View {
        Menu {
            Section("My designs · Saved automatically") {
                ForEach(0..<6,id:\.self) { i in
                    Button { change(i) } label: {
                        Label(Plans.titles[i],systemImage:plans.index == i ? "checkmark" : plans.layouts[i].isEmpty ? "square.dashed" : "square.grid.3x3")
                    }
                }
            }
            Section("Cup challenges") {
                ForEach(6..<9,id:\.self) { i in
                    Button { change(i) } label: {
                        Label(Plans.titles[i],systemImage:plans.solved.contains(i) ? "checkmark.seal.fill" : "flag")
                    }
                }
            }
        } label: {
            HStack(spacing:7) {
                Image(systemName:plans.challenge ? "flag.fill" : "square.stack.3d.up")
                Text(Plans.titles[plans.index]).fontWeight(.semibold)
                Image(systemName:"chevron.down").font(.system(size:10,weight:.bold))
            }
            .padding(.horizontal,12).frame(height:34)
            .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
        }
        .menuStyle(.button).menuIndicator(.hidden).fixedSize().disabled(!shop.ready)
        .help("Open a design or cup challenge")
    }

    @ViewBuilder var board: some View {
        ZStack {
            Canvas { g,_ in
                g.scaleBy(x:20,y:20)
                g.board(running)
                if shop.ready {
                    for (i,p) in parts.enumerated() {
                        if running && [.spinner,.lift,.marble].contains(p.part) { continue }
                        if !running && moving == i && ghost != nil { continue }
                        g.drawPiece(p, live:running, selected:!running && selected == i, blue:p.part == .marble && parts.prefix(i).filter { $0.part == .marble }.count%2 == 1)
                    }
                }
            }.drawingGroup()
            if let run = shop.session {
                if shop.playing && !reduced {
                    DMAnimation(c,fps:30) { time in
                        let machine = run.frame(time,sound:plans.sound && !c.isPreview)
                        movingParts(machine)
                    }
                } else {
                    movingParts(run.machine)
                }
            } else if !shop.ready || (empty && ghost == nil && tool == nil) {
                VStack(spacing:7) {
                    Image(systemName: shop.ready ? "square.grid.3x3" : "square.stack.3d.up")
                        .font(.system(size:26)).foregroundStyle(Color.aqua)
                    Text(shop.ready ? "Build a marble run" : shop.error.isEmpty ? "Opening your designs" : "Saved boards unavailable")
                        .font(.system(size:19,weight:.bold,design:.rounded))
                    Text(shop.ready ? "Drag a ramp here, then place a marble above it." : shop.error.isEmpty ? "Loading the pegboard" : "Retry to open your designs.")
                }
                .padding(.horizontal,24).padding(.vertical,20)
                .background(Color.ink(0x102e5c),in:RoundedRectangle(cornerRadius:16))
                .overlay(RoundedRectangle(cornerRadius:16).stroke(.white.opacity(0.22)))
                .allowsHitTesting(false)
            }
            if let ghost {
                Canvas { g,_ in
                    g.scaleBy(x:20,y:20)
                    g.drawPiece(ghost,selected:true,blue:parts.prefix(moving ?? parts.count).filter { $0.part == .marble }.count%2 == 1)
                }.allowsHitTesting(false)
            }
        }
        .contentShape(Rectangle())
        .gesture(drag(nil),including:!running && shop.ready ? .all : .none)
    }

    func movingParts(_ m: Machine) -> some View {
        Canvas { g,_ in
            g.scaleBy(x:20,y:20)
            for (i,p) in m.pieces.enumerated() where p.part == .spinner || p.part == .lift {
                g.drawPiece(p,live:true,rotor:m.rotors[i].angle,time:m.elapsed)
            }
            for (i,b) in m.balls.enumerated() { g.ball(b.p,0.55,spin:b.spin,blue:i%2==1) }
        }
        .clipShape(RoundedRectangle(cornerRadius:12))
        .onChange(of:m.deliveries) { _,count in shop.returns = count }
        .onChange(of:m.settled) { _,still in if still { shop.pause() } }
        .onChange(of:m.won) { _,done in if done { shop.finish() } }
    }

    var hint: String {
        if !shop.error.isEmpty { return shop.error }
        if !shop.ready { return "Opening your designs" }
        if won { return plans.challenge ? "Challenge complete! The marble reached the cup." : "All marbles reached a cup!" }
        if running {
            if reduced { return "Reduce Motion is on. Use Step to advance the run." }
            if shop.session?.machine.settled == true { return "Marbles at rest • Edit the track or restart." }
            return shop.playing ? (plans.challenge ? "Guide the marble into the cup." : "Running • Close the popup to pause.") : "Paused • Resume or edit the track."
        }
        if let selected {
            let p = parts[selected]
            if p.fixed { return p.part.rawValue + " • Fixed challenge piece" }
            if p.part == .lift { return "Lift • Follow the arrows from wheel to wheel." }
            return p.part.rawValue + " selected • Drag to move"
        }
        if parts.count >= 64 { return "Board full • Select a part to remove it." }
        if let tool { return "Click the board to place a " + tool.rawValue.lowercased() + "." }
        if plans.challenge { return "Reach the cup • Starting pieces are fixed." }
        if !canGo { return "Add a marble above the track to start." }
        return "Drag parts onto the board. Select one to rotate or remove it."
    }
    var status: some View {
        HStack(spacing:8) {
            Image(systemName:won ? "checkmark.seal.fill" : plans.challenge ? "flag.fill" : running ? "gearshape.2" : "hand.draw")
                .foregroundStyle(Color.aqua)
            Text(hint).lineLimit(1)
            Spacer(minLength:0)
            if !shop.error.isEmpty {
                Button("Retry") { if shop.ready { shop.save() } else { shop.load() } }.foregroundStyle(Color.amber)
            } else if !running,let index = selected,!parts[index].fixed {
                if ![Part.marble,.bumper].contains(parts[index].part) {
                    ForEach([-1,1],id:\.self) { direction in
                        Button {
                            var copy = parts
                            copy[index].rotate(direction)
                            shop.edit(copy)
                        } label: {
                            Label(direction == 1 ? "Right" : "Left",systemImage:direction == 1 ? "rotate.right" : "rotate.left").padding(6)
                        }.help(direction == 1 ? "Rotate clockwise" : "Rotate counterclockwise")
                    }
                }
                Button {
                    clearSelection()
                    var copy = parts; copy.remove(at:index); shop.edit(copy)
                } label: { Label("Remove",systemImage:"trash").padding(6) }
                .keyboardShortcut(.delete,modifiers:[])
            } else if tool != nil {
                Button("Cancel") { clearSelection() }.foregroundStyle(Color.amber)
            } else if !running && shop.ready {
                Label(plans.challenge && plans.solved.contains(plans.index) ? "Solved" : "Auto-save",systemImage:"checkmark.circle")
                    .foregroundStyle(Color.aqua)
            }
        }.padding(.horizontal,4).foregroundStyle(Color.ice.opacity(0.9))
    }

    var tray: some View {
        HStack(spacing:7) {
            ForEach(palette,id:\.self) { part in
                VStack(spacing:3) {
                    Canvas { g,size in
                        g.translateBy(x:size.width/2,y:size.height/2)
                        let scale: Double = switch part {
                        case .ramp,.funnel: 8
                        case .curve: 7.4
                        case .lift,.spinner: 6.1
                        case .marble: 21
                        case .bumper: 14
                        case .cup: 10
                        }
                        g.scaleBy(x:scale,y:scale)
                        g.drawPiece(Piece(part,0,0),mini:true)
                    }.frame(height:32)
                    Text(part.rawValue).font(.system(size:12,weight:.semibold,design:.rounded))
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Color.ink(hover == part || tool == part ? 0x264d77 : 0x1b3354),in:RoundedRectangle(cornerRadius:10))
                .overlay(RoundedRectangle(cornerRadius:10).stroke(tool == part ? Color.amber : .ice.opacity(0.14)))
                .contentShape(Rectangle())
                .onHover { on in hover = on ? part : nil }
                .gesture(drag(part))
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { clearSelection(); tool = part }
            }
        }.disabled(!shop.ready || parts.count >= 64)
    }

    var playback: some View {
        HStack(spacing:16) {
            Button { shop.editMode() } label: { Label("Edit track",systemImage:"pencil.and.ruler") }
            Button { shop.editMode(); shop.go() } label: { Label("Restart",systemImage:"arrow.clockwise") }
            Spacer()
            if plans.challenge && won {
                Button("Next challenge") { change(plans.index == 8 ? 6 : plans.index+1) }
            } else if parts.contains(where: { $0.part == .lift }) {
                HStack(spacing:8) {
                    Image(systemName:"arrow.up.circle")
                    Text("Lift returns")
                    Text(String(shop.returns)).font(.system(size:22,weight:.bold,design:.rounded)).monospacedDigit().foregroundStyle(Color.amber)
                }
            } else {
                Label(plans.challenge ? "Cup challenge" : "Free build",systemImage:plans.challenge ? "flag" : "square.grid.3x3")
                    .foregroundStyle(Color.aqua)
            }
        }
        .buttonStyle(.bordered).controlSize(.large)
        .padding(.horizontal,18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(.white.opacity(0.065),in:RoundedRectangle(cornerRadius:12))
    }

    func drag(_ kind: Part?) -> some Gesture {
        DragGesture(minimumDistance:0,coordinateSpace:.named("workbench"))
            .onChanged { d in
                if start == nil {
                    start = d.startLocation
                    if kind == nil && tool == nil {
                        let p = V(d.startLocation.x/20,d.startLocation.y/20)
                        selected = parts.indices.reversed().first { parts[$0].hit(p) }
                        if let i = selected,!parts[i].fixed { moving = i }
                    }
                }
                guard CGRect(x:0,y:0,width:640,height:380).contains(d.location) else { ghost = nil; return }
                if let type = kind ?? tool {
                    var p = Piece(type,0,0)
                    p.snap(V(d.location.x/20,d.location.y/20))
                    ghost = p
                } else if let i = moving {
                    var p = parts[i]
                    p.snap(p.center + V(d.translation.width/20,d.translation.height/20))
                    ghost = p
                }
            }.onEnded { d in
                let piece = ghost, index = moving, tapped = selected
                clearSelection()
                if let piece {
                    var copy = parts
                    if let index { copy[index] = piece; selected = index }
                    else if copy.count < 64 { selected = copy.count; copy.append(piece) }
                    shop.edit(copy)
                } else if let kind, hypot(d.translation.width,d.translation.height)<5 {
                    tool = kind
                } else if kind == nil { selected = tapped }
            }
    }
}
