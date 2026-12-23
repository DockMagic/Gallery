import SwiftUI
import DockMagicKit

struct Workbench: View {
    let c: PopupContext
    @ObservedObject var studio: Studio
    @State private var tool = Instrument.pencil
    @State private var swatch = 7
    @State private var mirror = false
    @State private var playing = false
    @State private var gallery: Bool
    @State private var editingColor: Bool
    @State private var deletion: Int?
    @State private var draft: [UInt8]?
    @State private var last: Int?
    @State private var hover: Int?
    @State private var message = ""
    @State private var exporting = false
    @FocusState private var naming: Bool
    var sheet: Sheet { studio.album.active }
    init(c: PopupContext) {
        self.c = c
        _studio = ObservedObject(wrappedValue: Studio.display(c))
        _gallery = State(initialValue: c.previewExample == "Gallery")
        _editingColor = State(initialValue: c.previewExample == "Edit color")
    }
    var body: some View {
        VStack(spacing: 14) {
            header.frame(height: 38)
            if studio.phase != .ready {
                startup
            } else if gallery {
                library
            } else {
                HStack(spacing: 16) {
                    monitor
                    if editingColor {
                        ColorEditor(color: sheet.colors[swatch]) { value in
                            if let value { studio.change({ $0.colors[swatch] = value }) }
                            editingColor = false
                        }
                    } else { tools }
                }.frame(height: 360)
                sequence.frame(height: 114)
            }
        }
        .font(face(12)).foregroundStyle(ink)
        .padding(18)
        .frame(width: 592,height: 576)
        .background {
            let panel = RoundedRectangle(cornerRadius: 22,style: .continuous)
            panel.fill(LinearGradient(colors: [Color(rgb: 0xF9F3E7), shell, Color(rgb: 0xE4DBCB)], startPoint: .topLeading,endPoint: .bottomTrailing))
                .overlay(panel.strokeBorder(LinearGradient(colors: [.white, sand],startPoint: .top,endPoint: .bottom),lineWidth: 3))
        }
        .environment(\.colorScheme, .light)
        .onAppear { studio.start() }
    }
    var header: some View {
        HStack(spacing: 8) {
            Pixels(cells: Sheet.pencil,palette: Sheet().colors)
                .frame(width: 33,height: 33).padding(2).background(screen,in:RoundedRectangle(cornerRadius: 10))
            Text("Pixel Studio").font(face(22,.black)).tracking(-0.6).italic().fixedSize()
            Spacer(minLength: 2)
            HStack(spacing: 4) {
                ForEach(0..<4, id: \.self) { _ in
                    Capsule().fill(ink.opacity(0.65)).frame(width: 4,height: 19).shadow(color: .white,radius: 0,y: 1)
                }
            }.rotationEffect(.degrees(14))
            Spacer(minLength: 2)
            if studio.phase == .ready {
                Cap(icon: gallery ? "arrow.left" : "square.grid.2x2.fill", title: gallery ? "Editor" : "Gallery",width: 86,height: 32,tint: gallery ? mint : cream) {
                    gallery.toggle(); playing = false; deletion = nil; editingColor = false; message = ""
                }
                Cap(icon: "doc.on.doc",title: "Copy",width: 72,height: 32,help: "Copy this frame as an image") { export(copy: true) }
                    .keyboardShortcut("c",modifiers: .command)
                    .disabled(!canExport || naming)
                Cap(icon: "square.and.arrow.down",title: "Save PNG",width: 106,height: 32,tint: orange,help: "Save this frame as a transparent PNG") { export(copy: false) }
                    .keyboardShortcut("s",modifiers: .command)
                    .disabled(!canExport)
            } else { Screw() }
        }
    }
    var canExport: Bool { !gallery && !exporting && !editingColor && !playing && sheet.still != Sheet.blank }
    func export(copy: Bool) {
        guard let data = sheet.png(scale: 20) else { message = "Image failed"; return }
        exporting = true
        Task { @MainActor in
            defer { exporting = false }
            do {
                if copy { try await DM.copyImage(png: data) }
                else { try await DM.saveFile(name: "Pixel-\(sheet.current+1).png", data: data) }
                message = copy ? "Image copied" : "PNG saved"
            } catch DMError.cancelled { message = "" }
            catch DMError.permissionDenied { message = "Save access needed" }
            catch { message = copy ? "Copy failed" : "Save failed" }
        }
    }
    var startup: some View {
        let failed = studio.phase == .failed
        return VStack(spacing: 15) {
            Pixels(cells: Sheet.pencil,palette: Sheet().colors).frame(width: 96,height: 96)
            Text(failed ? "Couldn’t open your gallery" : "Opening your gallery").font(face(20,.heavy)).foregroundStyle(cream)
            if failed {
                Text("Your saved drawings haven’t been changed.").foregroundStyle(cream)
                Cap(icon: "arrow.clockwise",title: "Try again",width: 110,height: 32,tint: mint) { studio.start(retry: true) }
            }
        }.frame(maxWidth: .infinity,maxHeight: .infinity).background(screen,in:RoundedRectangle(cornerRadius: 16))
    }
    var monitor: some View {
        let playback = sheet
        return VStack(spacing: 0) {
            ZStack {
                if playing {
                    DMAnimation(c,fps: Double(playback.fps)) { seconds in
                        Pixels(cells: playback.frames[playback.index(at:seconds)], palette: playback.colors)
                    }.id(playback.fps)
                } else {
                    drawingArea
                }
            }
            .frame(width: 320,height: 320)
            .background(screen)
            .overlay(Rectangle().strokeBorder(ink.opacity(0.5), lineWidth: 1))
            .disabled(editingColor)
            HStack(spacing: 7) {
                Circle().fill(studio.saveError ? orange : mint).frame(width: 7,height: 7).shadow(color: mint.opacity(0.5),radius: 3)
                if studio.saveError {
                    Button("Unsaved · Retry") { studio.save() }.buttonStyle(.plain).foregroundStyle(orange)
                } else if !message.isEmpty {
                    Button(message) { message = "" }.buttonStyle(.plain).foregroundStyle(mint)
                } else if studio.album.items.isEmpty {
                    Text("Ready to draw")
                } else {
                    TextField("Name drawing",text: Binding(get: { sheet.name }, set: { value in
                        studio.change({ $0.name = String(value.prefix(22)) },record: false)
                    })).focused($naming).textFieldStyle(.plain).foregroundStyle(cream)
                        .onSubmit { naming = false }
                        .help("Rename this drawing")
                }
                Spacer(minLength: 1)
                Text("16 × 16").font(.system(size: 11,weight: .bold,design: .monospaced))
                Button { studio.change({ $0.grid.toggle() },record: false) } label: {
                    Image(systemName: "grid").frame(width: 26,height: 24).foregroundStyle(sheet.grid ? mint : cream)
                }.buttonStyle(.plain).help("Toggle grid").accessibilityLabel("Toggle grid")
            }.foregroundStyle(cream).frame(width: 318,height: 30)
        }
        .padding(.top,10)
        .frame(width: 340,height: 360)
        .background {
            RoundedRectangle(cornerRadius: 14,style: .continuous).fill(Color(rgb: 0x1A1D2C))
                .overlay(RoundedRectangle(cornerRadius: 14,style: .continuous).strokeBorder(.black.opacity(0.35),lineWidth: 3))
                .shadow(color: .white,radius: 0,y: 1)
        }
    }
    var drawingArea: some View {
        ZStack {
            Pixels(cells: draft ?? sheet.still,palette: sheet.colors,
                   ghost: sheet.onion && sheet.current > 0 ? sheet.frames[sheet.current-1] : nil,
                   grid: sheet.grid,checker: true)
            if let i = hover, draft == nil {
                Rectangle().strokeBorder(cream,lineWidth: 1.5).frame(width: 20,height: 20)
                    .position(x: CGFloat(i%16)*20+10,y: CGFloat(i/16)*20+10)
            }
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case .active(let p) = phase { hover = Sheet.cell(p,side:320) } else { hover = nil }
        }
        .gesture(DragGesture(minimumDistance: 0).onChanged { value in
            guard let i = Sheet.cell(value.location,side:320) else { return }
            naming = false; message = ""
            if tool == .pick {
                if sheet.still[i] > 0 { swatch = Int(sheet.still[i]) }
                last = i
                return
            }
            if tool == .fill && draft != nil { return }
            var cells = tool == .line ? sheet.still : (draft ?? sheet.still)
            let start = tool == .line ? Sheet.cell(value.startLocation,side:320) : last
            Sheet.stroke(&cells,start ?? i,i,tool == .erase ? 0 : UInt8(swatch),mirror: mirror,fill: tool == .fill)
            draft = cells; last = i
        }.onEnded { _ in
            if let draft { studio.change({ $0.frames[$0.current] = draft }) }
            if tool == .pick, let last { tool = sheet.still[last] == 0 ? .erase : .pencil }
            draft = nil; last = nil
        })
        .overlay {
            if studio.album.items.isEmpty && draft == nil && hover == nil {
                VStack(spacing: 6) {
                    Pixels(cells: Sheet.pencil,palette: Sheet().colors).frame(width: 80,height: 80)
                    Text("Draw on the grid").font(face(17,.heavy)).foregroundStyle(cream)
                        .padding(.horizontal,12).padding(.vertical,6).background(screen,in:Capsule())
                }.allowsHitTesting(false)
            }
        }
    }
    var kittenButton: some View {
        Button { openNew(true) } label: {
            HStack(spacing: 8) {
                Pixels(cells: Sheet.kitten.still,palette: Sheet.kitten.colors)
                    .frame(width: 38,height: 38).background(screen,in:RoundedRectangle(cornerRadius: 7))
                Text("Try a kitten").font(face(13,.heavy))
            }.padding(5).padding(.trailing,6)
        }.buttonStyle(KeyStyle(tint: mint))
    }
    func toolButton(_ item: Instrument?) -> some View {
        let active = item == nil ? mirror : tool == item
        let name = item?.rawValue ?? "Mirror"
        return Button {
            playing = false
            if let item { tool = item } else { mirror.toggle() }
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item?.symbol ?? "arrow.left.and.right.righttriangle.left.righttriangle.right.fill").font(face(19,.bold))
                    .frame(height: 22)
                Text(name).font(face(11))
            }.frame(width: 61,height: 51)
        }.buttonStyle(KeyStyle(tint: active ? (item == nil ? mint : orange) : cream,down: active))
            .help(item == nil ? "Mirror strokes across the vertical center" : item == .pick ? "Eyedropper · Pick a color from the grid" : name)
            .accessibilityLabel(name)
            .accessibilityValue(active ? "On" : "Off")
    }
    var tools: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Text("TOOLS").tracking(1.3).font(face(12,.heavy))
                Spacer()
                Cap(icon: "arrow.uturn.backward",help: "Undo") { playing = false; studio.undo() }
                    .disabled(studio.past.isEmpty || naming).keyboardShortcut("z",modifiers: .command)
                Cap(icon: "arrow.uturn.forward",help: "Redo") { playing = false; studio.undo(redo: true) }
                    .disabled(studio.future.isEmpty || naming).keyboardShortcut("z",modifiers: [.command,.shift])
            }
            Spacer().frame(height: 10)
            HStack(spacing: 8) { toolButton(.pencil); toolButton(.fill); toolButton(.line) }
            Spacer().frame(height: 9)
            HStack(spacing: 8) { toolButton(.erase); toolButton(.pick); toolButton(nil) }
            Spacer()
            HStack {
                Text("PALETTE").tracking(1.3).font(face(12,.heavy))
                Spacer()
                Cap(icon: "slider.horizontal.3",title: "Edit",width: 68,height: 26) { editingColor = true; playing = false }
            }
            Spacer().frame(height: 11)
            VStack(spacing: 8) {
                ForEach(0..<4,id: \.self) { row in
                    HStack(spacing: 8) {
                        ForEach(1...4,id: \.self) { col in
                            let i = row*4 + col
                            let color = sheet.colors[i]
                            Button {
                                swatch = i
                                if tool == .erase || tool == .pick { tool = .pencil }
                                playing = false
                            } label: {
                                ZStack {
                                    if i == swatch {
                                        Circle().fill(ink).frame(width: 19,height: 19)
                                        Image(systemName: "checkmark").font(face(11,.black)).foregroundStyle(.white)
                                    }
                                }.frame(width: 44,height: 34)
                            }.buttonStyle(KeyStyle(tint: Color(rgb: color),down: i == swatch,radius: 7))
                                .accessibilityLabel("Color \(i)").help(String(format:"#%06X",color))
                        }
                    }
                }
            }.padding(.bottom,3)
        }.frame(width: 200,height: 360)
    }
    func openNew(_ kitten: Bool) {
        studio.organize { $0.add(kitten: kitten) }
        reset()
    }
    func reset() {
        tool = .pencil; swatch = 7; mirror = false; playing = false
        gallery = false; message = ""; deletion = nil
    }
    func step(_ delta: Int) {
        studio.change({ $0.fps = min(12,max(1,$0.fps+delta)) },record: false)
    }
    var sequence: some View {
        // Scroll views may finish building an old row after a frame is removed.
        let sheet = self.sheet
        return VStack(spacing: 11) {
            HStack(spacing: 8) {
                Text("FRAMES").tracking(1.1).font(face(12,.heavy))
                Text("\(sheet.current+1) / \(sheet.frames.count)").monospacedDigit().foregroundStyle(muted)
                    .frame(minWidth: 38)
                Cap(icon: "plus.square.on.square",help: "Duplicate frame") {
                    playing = false; studio.change({ $0.insert(copy:true) })
                }.disabled(sheet.frames.count == Sheet.limit)
                Cap(icon: "trash", help: sheet.frames.count == 1 ? "Clear frame" : "Remove frame") {
                    playing = false; studio.change({ $0.remove() })
                }.disabled(sheet.frames.count == 1 && sheet.empty)
                Spacer(minLength: 0)
                Cap(icon: "square.2.layers.3d", title: "Onion skin",width: 104,tint: sheet.onion ? mint : cream,selected: sheet.onion,help: "Show the previous frame faintly") {
                    studio.change({ $0.onion.toggle() },record: false)
                }
                Spacer(minLength: 0)
                Cap(icon: "minus",width: 26,help: "Slower") { step(-1) }.disabled(sheet.fps == 1)
                Text("\(sheet.fps) FPS").font(face(12,.heavy)).monospacedDigit().frame(width: 46)
                    .help("Frames per second")
                Cap(icon: "plus",width: 26,help: "Faster") { step(1) }.disabled(sheet.fps == 12)
                Cap(icon: playing ? "stop.fill" : "play.fill",title: playing ? "Stop" : "Play",width: 78,height: 30,tint: orange,selected: playing) {
                    playing.toggle()
                }.disabled(sheet.frames.count < 2)
            }.frame(height: 32)
            ScrollViewReader { reader in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 7) {
                        ForEach(sheet.frames.indices,id: \.self) { i in
                            Button {
                                playing = false; message = ""
                                studio.change({ $0.current = i },record: false)
                            } label: {
                                Pixels(cells: sheet.frames[i],palette: sheet.colors,checker: true)
                                    .frame(width: 48,height: 48)
                                    .padding(3).background(screen,in:RoundedRectangle(cornerRadius: 7))
                                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(i == sheet.current ? orange : ink,lineWidth: i == sheet.current ? 3 : 1))
                            }.buttonStyle(.plain).id(i).accessibilityLabel("Frame \(i+1)").help("Frame \(i+1)")
                        }
                        if sheet.frames.count < Sheet.limit {
                            Button {
                                playing = false; studio.change({ $0.insert(copy:false) })
                            } label: {
                                VStack(spacing: 3) {
                                    Image(systemName:"plus").font(face(16))
                                    Text("New").font(face(11))
                                }.frame(width: 50,height: 48)
                            }.buttonStyle(KeyStyle()).help("Insert blank frame")
                        }
                        if studio.album.items.isEmpty {
                            Spacer().frame(width: 246)
                            kittenButton
                        }
                    }.padding(.horizontal,8).frame(height: 70)
                }
                .onAppear {
                    if sheet.current >= 8 { reader.scrollTo(sheet.current) }
                }
                .onChange(of: sheet.current) { _, i in
                    if sheet.frames.count > 8 { reader.scrollTo(i) }
                }
            }.frame(height: 70).background(Recess())
        }.disabled(editingColor)
    }
    var library: some View {
        let album = studio.album
        return VStack(spacing: 16) {
            HStack(spacing: 10) {
                Text("Gallery").font(face(20,.heavy))
                Text("\(album.items.count) / \(Album.limit)").foregroundStyle(muted)
                Spacer()
                Cap(icon: "cat.fill",title: "Try a kitten",width: 110,height: 32) { openNew(true) }
                    .disabled(album.items.count >= Album.limit)
                Cap(icon: "plus",title: "New drawing",width: 128,height: 32,tint: mint) { openNew(false) }
                    .disabled(album.items.count >= Album.limit)
            }
            if album.items.isEmpty {
                VStack(spacing: 16) {
                    Pixels(cells: Sheet.pencil,palette: Sheet().colors).frame(width: 96,height: 96)
                    Text("Your first drawing starts here").font(face(19,.heavy))
                    Text("Draw on the grid and your work will appear here automatically.")
                    Cap(icon: "pencil",title: "Start drawing",width: 140,height: 34,tint: mint) { gallery = false }
                }.foregroundStyle(cream).frame(maxWidth: .infinity,maxHeight: .infinity).background(screen,in: RoundedRectangle(cornerRadius: 12))
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating:GridItem(.flexible(),spacing: 12),count: 3),spacing: 14) {
                        ForEach(album.items.indices,id: \.self) { i in
                            let drawing = album.items[i]
                            let active = album.selected == i
                            VStack(spacing: 8) {
                                Button {
                                    if !active { studio.organize { $0.select(i) } }
                                    reset()
                                } label: {
                                    VStack(spacing: 6) {
                                        Pixels(cells: drawing.still,palette: drawing.colors,checker: true)
                                            .frame(width: 96,height: 96)
                                            .frame(maxWidth: .infinity).padding(.vertical,6)
                                            .background(screen,in: RoundedRectangle(cornerRadius: 9))
                                        Text(drawing.name.isEmpty ? "Untitled" : drawing.name)
                                            .font(face(14,.heavy)).lineLimit(1)
                                    }
                                }.buttonStyle(.plain).help("Edit and show on the Dock")
                                HStack {
                                    if active { Text("On Dock").foregroundStyle(Color(rgb: 0x126154)) }
                                    else { Text("\(drawing.frames.count) \(drawing.frames.count == 1 ? "frame" : "frames")") }
                                    Spacer()
                                    Cap(icon: "trash",height: 24,help: "Delete drawing") { deletion = i }
                                }
                            }.padding(10).background(cream,in: RoundedRectangle(cornerRadius: 12))
                                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(active ? orange : sand,lineWidth: active ? 3 : 1))
                        }
                    }.padding(12)
                }.background(Recess())
                if let index = deletion, album.items.indices.contains(index) {
                    HStack(spacing: 10) {
                        Text("Delete “" + String(album.items[index].name.prefix(14)) + "” and all frames?").lineLimit(1)
                        Spacer()
                        Cap(icon:"xmark",title:"Cancel",width:82) { deletion = nil }
                        Cap(icon:"trash",title:"Delete",width:82,tint:orange) {
                            deletion = nil
                            studio.organize { $0.delete(index) }
                        }
                    }
                } else {
                    Text("Select a drawing to edit it and play it on the Dock.").foregroundStyle(muted)
                }
            }
        }.frame(maxWidth: .infinity,maxHeight: .infinity)
    }
}
