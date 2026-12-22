import SwiftUI
import DockMagicKit

let charcoal = 0x282332.ink
let paper = 0xfffefa.ink
let putty = 0xf1efec.ink
let graphite = 0x686373.ink

struct Press: ButtonStyle {
    var prominent = false
    var active = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(prominent ? .white : active ? 0xa91b51.ink : charcoal)
            .background(prominent ? charcoal : active ? 0xffe8ef.ink : putty, in: RoundedRectangle(cornerRadius: 10))
            .opacity(!enabled ? 0.44 : configuration.isPressed ? 0.65 : 1)
            .contentShape(Rectangle())
    }
}

enum Panel { case png, colour }

struct Workshop: View {
    let c: PopupContext
    @ObservedObject var studio = Studio.shared
    @State var selection = 0
    @State var clean = false
    @State var panel: Panel?
    @State var canvasRect = CGRect.zero
    @State var original: Mix?
    @State var floating: Drop?
    @State var hovered: Int?
    @Environment(\.accessibilityReduceMotion) var reduce
    var mix: Mix { c.isPreview ? .example(c.previewExample) : studio.book.mix }
    var index: Int { min(selection, mix.drops.count - 1) }
    var favourites: [Mix] {
        if !c.isPreview { return studio.book.favourites }
        if c.previewState == .empty || c.previewState == .loading || c.previewState == .failed { return [] }
        var other = Mix.start
        other.drops = [Drop(0x004352,0.15,0.2), Drop(0x12c893,0.62,0.75), Drop(0xcaff4a,0.9,0.1)]
        return [.example("Radial"),.example("Linear"),other]
    }
    var loved: Bool { favourites.contains(mix) }
    var visiblePanel: Panel? {
        if !c.isPreview { return panel }
        if c.previewExample == "PNG size" { return .png }
        if c.previewExample == "Edit colour" { return .colour }
        return nil
    }
    var state: Studio.State {
        if !c.isPreview { return studio.state }
        if c.previewState == .loading { return .loading }
        return c.previewState == .failed ? .failed : .ready
    }

    var body: some View {
        VStack(spacing: 10) {
            header.padding(.bottom,4)
            canvas
            toolbar
            palette
            Rectangle().fill(charcoal.opacity(0.1)).frame(height: 1)
            gallery
            footer
        }
        .padding(18)
        .disabled(state != .ready || visiblePanel != nil)
        .background(paper)
        .overlay(alignment: .topLeading) {
            if let d = floating {
                Bead(rgb: d.rgb, size: 34).position(x: d.x, y: d.y).allowsHitTesting(false)
            }
        }
        .coordinateSpace(name: "studio")
        .overlay {
            if state != .ready {
                dialog {
                    Image(systemName: state == .loading ? "drop.fill" : "exclamationmark.circle")
                        .font(.system(size: 26)).foregroundStyle(0x773bde.ink)
                    Text(state == .loading ? "Opening your studio" : "Couldn’t open your studio")
                        .font(.system(size: 18, weight: .semibold))
                    if state == .failed {
                        Text("Your saved colours haven’t been changed.")
                        Button("Try again") { Task { await studio.load() } }.buttonStyle(.bordered)
                    } else {
                        Text("Restoring your mix and favourites").foregroundStyle(graphite)
                    }
                }
            } else if let visiblePanel {
                dialog {
                    if visiblePanel == .png {
                        PNGOptions(width: String(studio.book.width), height: String(studio.book.height)) { w,h in
                            panel = nil
                            if let w, let h { studio.export(width: w, height: h) }
                        }
                    } else {
                        ColourOptions(value: mix.drops[index].rgb.hex) { rgb in
                            panel = nil
                            if let rgb {
                                var next = mix
                                next.drops[index].rgb = rgb
                                studio.replace(next)
                            }
                        }
                    }
                }
            }
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(charcoal)
        .environment(\.colorScheme, .light)
        .task { if !c.isPreview { await studio.load() } }
        .onDisappear { finishMove() }
    }

    func dialog<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        ZStack {
            charcoal.opacity(0.28).onTapGesture { panel = nil }
            VStack(spacing: 16) { content() }
                .frame(width: 304).padding(24)
                .background(paper, in: RoundedRectangle(cornerRadius: 20))
                .compositingGroup().shadow(color: .black.opacity(0.15), radius: 20, y: 8)
        }
    }
    var header: some View {
        HStack(spacing: 6) {
            (Text("Gradient ") + Text("Pour").italic())
                .font(.system(size: 26, weight: .semibold, design: .serif))
                .tracking(-0.7)
            Spacer(minLength: 0)
            HStack(spacing: 1) {
                ForEach(Style.allCases, id: \.self) { style in
                    Button {
                        var next = mix
                        next.style = style
                        studio.replace(next)
                        clean = false
                    } label: {
                        Label(style.rawValue, systemImage: style.symbol)
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 83, height: 30)
                    }
                    .buttonStyle(Press(prominent: style == mix.style))
                }
            }
            .padding(3).background(putty, in: RoundedRectangle(cornerRadius: 12))
        }.lineLimit(1)
    }

    var canvas: some View {
        GeometryReader { g in
            let size = g.size
            ZStack {
                Wash(mix: mix).clipShape(RoundedRectangle(cornerRadius: 16))
                    .contentShape(Rectangle()).onTapGesture { clean.toggle() }
                if !clean {
                    ForEach(mix.drops.indices, id: \.self) { i in
                        handle(i, size)
                    }
                }
            }
            .coordinateSpace(name: "paint")
            .preference(key: PaintFrame.self, value: g.frame(in: .named("studio")))
            .onPreferenceChange(PaintFrame.self) { canvasRect = $0 }
        }
    }
    func handle(_ i: Int, _ size: CGSize) -> some View {
        let d = mix.drops[i]
        let selected = i == index
        let radius = selected ? 16.0 : 13.0
        let centre = mix.style == .radial && i == 0
        return Bead(rgb: d.rgb, size: 2 * radius)
            .overlay {
                if selected {
                    Circle().strokeBorder(.white, lineWidth: 2.5).padding(-4)
                        .shadow(color: .black.opacity(0.22), radius: 2)
                }
                if centre {
                    Circle().fill(charcoal).frame(width: 8, height: 8).overlay(Circle().stroke(.white, lineWidth: 1.5))
                }
            }
            .frame(width: 44, height: 44).contentShape(Circle())
            .position(x: min(size.width-23,max(23,d.x * size.width)), y: min(size.height-23,max(23,d.y * size.height)))
            .zIndex(selected ? 1 : 0)
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .named("paint"))
                .onChanged { v in
                    selection = i
                    if original == nil { original = mix }
                    guard hypot(v.translation.width,v.translation.height) > 1, studio.book.mix.drops.indices.contains(i) else { return }
                    var next = mix
                    next.drops[i].x = min(1,max(0,v.location.x / size.width))
                    next.drops[i].y = min(1,max(0,v.location.y / size.height))
                    studio.book.mix = next
                }.onEnded { _ in finishMove() })
            .accessibilityLabel("\(centre ? "Centre drop" : "Drop") \(i+1), \(d.rgb.hex)")
            .accessibilityAction { selection = i }
            .help(centre ? "Radial centre" : "Drag to move · Click to select")
    }
    func finishMove() {
        if let original {
            studio.replace(studio.book.mix, previous: original)
            self.original = nil
        }
    }
    func tool(_ symbol: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 34, height: 34)
        }.buttonStyle(Press()).help(label).accessibilityLabel(label)
    }
    var toolbar: some View {
        HStack(spacing: 6) {
            Button { panel = .colour } label: {
                HStack(spacing: 6) {
                    Circle().fill(mix.drops[index].rgb.ink).frame(width: 16, height: 16)
                        .overlay(Circle().stroke(charcoal.opacity(0.14)))
                    Text(mix.drops[index].rgb.hex).monospaced()
                    Image(systemName: "pencil")
                }.frame(width: 122,height: 34)
            }.buttonStyle(Press()).help("Edit selected colour")
            tool("trash", mix.drops.count == 2 ? "Keep at least two drops" : "Remove selected drop") {
                var next = mix
                next.drops.remove(at: index)
                selection = 0
                studio.replace(next)
            }.disabled(mix.drops.count <= 2 || clean)
            Spacer(minLength: 0)
            tool("arrow.uturn.backward", "Undo") {
                studio.undo()
                selection = 0
                clean = false
            }.disabled(studio.history.isEmpty).keyboardShortcut("z")
            tool("shuffle", "Shuffle colours") {
                studio.replace(.shuffled(style: mix.style))
                selection = 0
                clean = false
            }
            tool(clean ? "eye.slash" : "eye", clean ? "Show drops" : "Hide drops") { clean.toggle() }
            Button {
                if !loved && favourites.count >= Sketchbook.capacity {
                    studio.announce("Gallery full. Unheart a favourite first.")
                } else {
                    studio.book.toggle()
                    studio.save()
                }
            } label: {
                Label(loved ? "Favourited" : "Favourite", systemImage: loved ? "heart.fill" : "heart")
                    .frame(width: 114,height: 34)
            }.buttonStyle(Press(active: loved)).help(loved ? "Remove from favourites" : "Add to favourites")
        }
    }

    var palette: some View {
        VStack(spacing: 4) {
            HStack {
                if studio.saveFailed {
                    Button("Changes unsaved · Retry") { studio.save() }.buttonStyle(.plain).foregroundStyle(0xb72e45.ink)
                } else if !studio.message.isEmpty {
                    Text(studio.message).foregroundStyle(charcoal)
                } else if studio.exporting {
                    Text("Preparing PNG")
                } else if mix.drops.count == Mix.limit {
                    Text("Remove a drop to add another")
                } else {
                    Text(mix.style == .mesh ? "Drag a colour onto the canvas" : mix.style.help)
                }
                Spacer()
                Text("\(mix.drops.count) of \(Mix.limit) drops").monospacedDigit()
            }.foregroundStyle(graphite).font(.system(size: 12, weight: .medium)).frame(height: 18)
            HStack(spacing: 0) {
                ForEach(Mix.pigments, id: \.self) { rgb in
                    Bead(rgb: rgb, size: min(36,(c.size.width-36)/15))
                        .scaleEffect(hovered == rgb ? 1.09 : 1)
                        .frame(maxWidth: .infinity).frame(height: 42)
                        .contentShape(Rectangle())
                        .onHover { inside in hovered = inside ? rgb : nil }
                        .gesture(pour(rgb))
                        .accessibilityLabel("Add \(rgb.hex)")
                        .accessibilityAction { add(rgb, at: nil) }
                        .help("Click or drag to add \(rgb.hex)")
                }
            }
        }
    }
    func pour(_ rgb: Int) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("studio"))
            .onChanged { v in
                guard mix.drops.count < Mix.limit else { return }
                floating = Drop(rgb, min(c.size.width-20,max(20,v.location.x)), min(c.size.height-20,max(20,v.location.y)))
            }
            .onEnded { v in
                floating = nil
                if canvasRect.contains(v.location) { add(rgb, at: v.location) }
                else if hypot(v.translation.width,v.translation.height) < 4 { add(rgb, at: nil) }
            }
    }
    func add(_ rgb: Int, at point: CGPoint?) {
        guard mix.drops.count < Mix.limit else { return }
        var next = mix
        let x = point.map { ($0.x-canvasRect.minX)/canvasRect.width } ?? Double.random(in: 0.15...0.85)
        let y = point.map { ($0.y-canvasRect.minY)/canvasRect.height } ?? Double.random(in: 0.15...0.85)
        next.drops.append(Drop(rgb,x,y))
        clean = false
        withAnimation(reduce ? nil : .easeOut(duration: 0.42)) {
            selection = next.drops.count - 1
            studio.replace(next)
        }
    }
    var gallery: some View {
        HStack(spacing: 14) {
            Text("Favourites").font(.system(size: 14,weight: .semibold))
            if favourites.isEmpty {
                HStack(spacing: 7) {
                    Image(systemName: "heart")
                    Text("Click Favourite to keep this mix here.")
                }.font(.system(size: 12)).foregroundStyle(graphite)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(putty.opacity(0.6), in: RoundedRectangle(cornerRadius: 10))
            } else {
                ScrollView(.horizontal) {
                    LazyHStack(spacing: 8) {
                        ForEach(Array(favourites.enumerated()), id: \.offset) { i, fav in
                            Button {
                                selection = 0
                                clean = false
                                studio.replace(fav)
                            } label: {
                                Wash(mix: fav).frame(width: 74, height: 42)
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                                    .padding(3)
                                    .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(mix == fav ? charcoal : .clear,lineWidth: 1.5))
                            }.buttonStyle(.plain).help("Open \(fav.style.rawValue.lowercased()) mix")
                                .accessibilityLabel("Favourite \(i+1), \(fav.style.rawValue)")
                        }
                    }
                }.scrollIndicators(.hidden)
            }
        }.frame(height: 48)
    }
    var footer: some View {
        HStack(spacing: 8) {
            Button { studio.copy(swift: false) } label: {
                Label("Copy CSS", systemImage: "doc.on.doc").frame(maxWidth: .infinity).frame(height: 38)
            }.buttonStyle(Press())
            Button { studio.copy(swift: true) } label: {
                Label("Copy SwiftUI", systemImage: "chevron.left.forwardslash.chevron.right").frame(maxWidth: .infinity).frame(height: 38)
            }.buttonStyle(Press())
            Button { panel = .png } label: {
                Label("Save PNG", systemImage: "arrow.down.to.line").frame(maxWidth: .infinity).frame(height: 38)
            }.buttonStyle(Press(prominent: true)).disabled(studio.exporting)
        }.font(.system(size: 13,weight: .semibold))
    }
}

struct PaintFrame: PreferenceKey {
    static var defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { value = nextValue() }
}
