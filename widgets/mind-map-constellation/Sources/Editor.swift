import SwiftUI
import DockMagicKit

private struct ChartButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.semibold))
            .padding(.horizontal,11).frame(height:32)
            .foregroundStyle(primary ? ink : pearl)
            .background(primary ? gold : Color.white.opacity(0.075),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(primary ? gold : Color.white.opacity(0.16)))
            .opacity(!enabled ? 0.47 : configuration.isPressed ? 0.68 : 1)
            .contentShape(Rectangle())
    }
}

private enum Sheet { case maps, export, deleteMap, deleteBranch }

struct Editor: View {
    let c: PopupContext
    @ObservedObject var store: AtlasStore
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var pan = CGPoint.zero
    @State private var panning = CGSize.zero
    @State private var moving = Set<Int>()
    @State private var displacement = CGPoint.zero
    @State private var focusID = UUID()
    @State private var sheet: Sheet?
    @State private var notice: String?

    init(c: PopupContext) {
        self.c = c
        if c.isPreview {
            let sample = AtlasStore()
            sample.atlas = exampleAtlas(c.previewState,c.previewExample)
            sample.ready = c.previewState != .loading && c.previewState != .failed
            sample.loadError = c.previewState == .failed
            store = sample
            if c.previewExample == "Maps" { _sheet = State(initialValue:.maps) }
            if c.previewExample == "Export" { _sheet = State(initialValue:.export) }
        } else { store = .shared }
    }
    private var map: SkyMap { store.atlas.map }
    private var selected: Idea { map.current }
    private var blank: Bool { map.stars.count == 1 && map.stars[0].title.isEmpty }
    private var spring: Animation? { reduced ? nil : .spring(response:0.48,dampingFraction:0.72) }
    private var viewport: CGSize { CGSize(width:c.size.width,height:c.size.height-166) }
    private var scale: CGFloat { min(viewport.width/640,viewport.height/390) }

    var body: some View {
        VStack(spacing:0) {
            header.frame(height:62)
            rule
            if store.ready {
                stage
                rule
                controls.frame(height:102)
            } else {
                waiting
            }
        }
        .background(ink)
        .foregroundStyle(pearl)
        .overlay(alignment:.topTrailing) {
            if let sheet { overlay(sheet) }
        }
        .task {
            if !c.isPreview { await store.load(); reveal() }
        }
        .onChange(of:sheet) { _,next in if next == nil { focusID = UUID() } }
        .onChange(of:store.ready) { _,loaded in if loaded { reveal() } }
        .onChange(of:c.size) { _,_ in reveal() }
    }

    private var header: some View {
        HStack(spacing:8) {
            NorthStar().frame(width:33,height:33)
            Text("Idea Constellation").font(.system(size:22,weight:.semibold,design:.serif))
            Spacer(minLength:0)
            Button { sheet = .maps } label: {
                HStack(spacing:6) { Image(systemName:"square.stack"); Text("Maps"); Image(systemName:"chevron.down").font(.system(size:10,weight:.bold)) }
            }
            Button { switchMap { $0.create() } } label: {
                HStack(spacing:5) { Image(systemName:"plus"); Text("New map") }
            }
            Button { sheet = .export } label: {
                HStack(spacing:6) { Image(systemName:"square.and.arrow.up"); Text("Export") }
            }.disabled(blank)
        }
        .buttonStyle(ChartButton()).disabled(!store.ready)
        .padding(.horizontal,18)
    }
    private var rule: some View {
        LinearGradient(colors:[gold.opacity(0.15),gold.opacity(0.54),gold.opacity(0.15)],startPoint:.leading,endPoint:.trailing).frame(height:1)
    }
    private var waiting: some View {
        ZStack {
            Sky()
            VStack(spacing:14) {
                NorthStar().frame(width:64,height:64)
                Text(store.loadError ? "Couldn’t open your maps" : "Opening your maps")
                    .font(.system(size:21,weight:.medium,design:.serif)).padding(6).background(panel,in:Capsule())
                if store.loadError {
                    Button("Try again") { Task { await store.load(); reveal() } }.buttonStyle(ChartButton(primary:true))
                }
            }
        }
    }

    private var stage: some View {
        GeometryReader { g in
            let origin = CGPoint(x:g.size.width/2+panning.width,y:g.size.height/2+panning.height)
            ZStack {
                Sky().drawingGroup()
                Color.clear.contentShape(Rectangle()).allowsHitTesting(!blank)
                    .gesture(DragGesture().onChanged { panning = $0.translation }.onEnded { v in
                        pan = pan + CGPoint(x:v.translation.width,y:v.translation.height)
                        panning = .zero
                    })
                Chart(map:map,center:origin+pan,scale:scale,moving:moving,delta:displacement,select:select,drag:drag)
                if blank && moving.isEmpty {
                    Text("Type a title below, then press Tab to add a child.")
                        .font(.system(size:14)).foregroundStyle(dim).padding(7)
                        .background(panel,in:Capsule())
                        .position(x:origin.x+pan.x+selected.point.x*scale,y:origin.y+pan.y+selected.point.y*scale+91)
                        .allowsHitTesting(false)
                }
            }.coordinateSpace(name:"chart").contentShape(Rectangle()).clipped()
        }
    }

    private var controls: some View {
        VStack(spacing:9) {
            HStack(spacing:8) {
                HStack(spacing:8) {
                    Image(systemName:"pencil").font(.system(size:15)).foregroundStyle(gold)
                    let prompt = selected.id == 0 ? "Map title" : "Name this idea"
                    if c.isPreview {
                        Text(selected.title.isEmpty ? prompt : selected.title).font(.system(size:15,weight:.medium))
                            .foregroundStyle(selected.title.isEmpty ? dim : pearl)
                            .frame(maxWidth:.infinity,alignment:.leading).lineLimit(1)
                    } else {
                        Entry(text:selected.text,placeholder:prompt,focusID:focusID,change:rename,add:add)
                            .frame(maxWidth:.infinity).frame(height:20)
                    }
                }
                .padding(.horizontal,11).frame(height:36)
                .background(Color.black.opacity(0.23),in:RoundedRectangle(cornerRadius:9))
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(gold.opacity(0.52)))
                Button { add(true) } label: { action("Child","Tab") }
                    .buttonStyle(ChartButton(primary:true)).disabled(selected.title.isEmpty)
                Button { add(false) } label: { action("Sibling","Return") }
                    .disabled(selected.title.isEmpty || selected.parent == nil)
                Button { edit { $0.fold() } } label: {
                    Text(selected.folded ? "Expand" : "Collapse").frame(width:58)
                }.disabled(map.children(selected.id).isEmpty)
                Button { sheet = .deleteBranch } label: { Image(systemName:"trash") }
                    .disabled(selected.id == 0).help("Delete branch").accessibilityLabel("Delete branch")
            }.buttonStyle(ChartButton())
            HStack(spacing:6) {
                Text("Branch").font(.system(size:12,weight:.medium)).foregroundStyle(dim).padding(.trailing,3)
                ForEach(Mark.allCases,id:\.self) { choice in
                    Button {
                        edit { m in m.update { $0.mark = choice == .star ? nil : choice }; m.makeRoom() }
                    } label: {
                        Image(systemName:choice.icon).font(.system(size:15,weight:.medium))
                            .foregroundStyle(choice.color).frame(width:29,height:29)
                            .background(choice.color.opacity((selected.mark ?? .star) == choice ? 0.2 : 0.07),in:Circle())
                            .overlay(Circle().strokeBorder(choice.color.opacity((selected.mark ?? .star) == choice ? 0.9 : 0.14)))
                            .contentShape(Circle())
                    }.help(choice == .star ? "Use parent colour" : choice.rawValue.capitalized)
                        .accessibilityLabel(choice == .star ? "Use parent colour" : choice.rawValue.capitalized)
                }
                Spacer(minLength:2)
                if store.saveError {
                    Button("Unsaved · Retry") { store.save() }.foregroundStyle(gold)
                } else if selected.text.count >= 75 && notice == nil {
                    Text("\(selected.text.count) of 80").foregroundStyle(gold)
                } else if let notice {
                    Button { self.notice = nil } label: {
                        HStack { Text(notice); Image(systemName:"xmark") }
                    }.foregroundStyle(gold)
                } else {
                    Text(map.stars.count == 1 ? "1 idea" : "\(map.stars.count) ideas")
                        .monospacedDigit().foregroundStyle(dim)
                }
                Divider().frame(height:14).padding(.horizontal,5)
                Button { withAnimation(spring) { pan = map.stars[0].point * (-scale) } } label: {
                    HStack(spacing:5) { Image(systemName:"scope"); Text("Center") }.frame(height:28)
                }.help("Center the map. Drag the sky to pan.")
            }
            .font(.system(size:12,weight:.medium)).buttonStyle(.plain)
        }.padding(.horizontal,18)
    }

    private func action(_ title: String, _ key: String) -> some View {
        HStack(spacing:5) {
            Image(systemName:"plus").font(.system(size:11,weight:.bold))
            Text(title)
            Text(key).font(.system(size:11,weight:.medium)).padding(.horizontal,4).padding(.vertical,2)
                .background(Color.black.opacity(0.13),in:RoundedRectangle(cornerRadius:4))
        }
    }

    private func overlay(_ active: Sheet) -> some View {
        ZStack(alignment:.topTrailing) {
            Color.black.opacity(0.24).contentShape(Rectangle()).onTapGesture { sheet = nil }
            VStack(alignment:.leading,spacing:12) {
                switch active {
                case .maps:
                    Text("Your maps").font(.system(size:18,weight:.semibold,design:.serif))
                    ScrollView {
                        VStack(spacing:5) {
                            ForEach(Array(store.atlas.maps.enumerated()),id:\.element.id) { i, item in
                                Button { switchMap { $0.index = i } } label: {
                                    HStack {
                                        MiniMap(map:item).frame(width:44,height:29)
                                        Text(item.title).lineLimit(1)
                                        Spacer()
                                        if i == store.atlas.index { Image(systemName:"checkmark").foregroundStyle(gold) }
                                    }.padding(5).background(ink,in:RoundedRectangle(cornerRadius:8))
                                }
                            }
                        }
                    }.frame(height:min(274,CGFloat(store.atlas.maps.count)*44))
                    Button("Delete current map") { sheet = .deleteMap }.foregroundStyle(Color(red:1,green:0.66,blue:0.58))
                case .export:
                    Text("Copy to clipboard").font(.system(size:18,weight:.semibold,design:.serif))
                    Button { export(true) } label: { Label("Picture • PNG",systemImage:"photo").frame(height:26) }
                    Button { export(false) } label: { Label("Indented text outline",systemImage:"list.bullet.indent").frame(height:26) }
                    Text("The picture shows visible stars. The outline includes collapsed ideas.").font(.system(size:12)).foregroundStyle(dim).fixedSize(horizontal:false,vertical:true)
                case .deleteMap,.deleteBranch:
                    Text(active == .deleteMap ? "Delete this map?" : "Delete this branch?").font(.headline)
                    Text(active == .deleteMap ? map.title : selected.label).lineLimit(2)
                    Text("This also deletes all its children.").foregroundStyle(dim)
                    HStack {
                        Button("Cancel") { sheet = nil }.buttonStyle(ChartButton())
                        Button("Delete") {
                            if active == .deleteMap { switchMap { $0.deleteMap() } }
                            else { edit { $0.remove() }; sheet = nil }
                        }.buttonStyle(ChartButton(primary:true))
                    }
                }
            }
            .buttonStyle(.plain).font(.system(size:14,weight:.medium)).padding(16)
            .frame(width:265,alignment:.leading)
            .background(panel,in:RoundedRectangle(cornerRadius:14))
            .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(gold.opacity(0.46)))
            .shadow(color:.black.opacity(0.48),radius:12,y:5).padding(.top,54).padding(.trailing,18)
        }
    }

    private func export(_ image: Bool) {
        sheet = nil
        let snapshot = map
        Task { @MainActor in
            do {
                if image {
                    guard let data = Picture.png(snapshot) else { notice = "Picture failed"; return }
                    try await DM.copyImage(png:data)
                } else { try await DM.copy(snapshot.outline) }
                notice = image ? "Picture copied" : "Outline copied"
            } catch { notice = "Copy failed" }
        }
    }

    private func reveal() {
        if blank { pan = selected.point * (-scale); return }
        let p = selected.point * scale + pan
        let x = viewport.width/2-selected.bounds.width/2-16
        let top = -viewport.height/2+selected.radius+16
        let bottom = viewport.height/2-selected.radius-selected.labelSize.height-22
        pan = pan + CGPoint(x:min(x,max(-x,p.x))-p.x,y:min(bottom,max(top,p.y))-p.y)
    }
    private func switchMap(_ change: (inout Atlas) -> Void) {
        sheet = nil
        notice = nil
        change(&store.atlas)
        pan = .zero
        reveal()
        focusID = UUID()
        store.save()
    }
    private func edit(_ change: (inout SkyMap) -> Void) {
        guard sheet == nil || sheet == .deleteBranch else { return }
        notice = nil
        withAnimation(spring) {
            change(&store.atlas.map)
            reveal()
        }
        focusID = UUID()
        store.save()
    }
    private func rename(_ text: String) {
        notice = nil
        withAnimation(spring) {
            store.atlas.map.rename(text)
            reveal()
        }
        store.save()
    }
    private func add(_ child: Bool) {
        guard sheet == nil else { return }
        if selected.title.isEmpty { focusID = UUID(); return }
        edit { $0.add(child:child) }
    }
    private func select(_ id: Int) {
        edit { m in
            m.selection = id
            if m.current.folded { m.fold() }
        }
    }
    private func drag(_ id: Int, _ d: CGPoint, _ ended: Bool) {
        guard !blank else { return }
        if moving.isEmpty {
            store.atlas.map.selection = id
            moving = map.branch(id)
        }
        if ended {
            let offset = map.safeMove(d * (1/scale))
            withAnimation(spring) {
                store.atlas.map.move(offset)
                displacement = .zero
                moving = []
                reveal()
            }
            focusID = UUID()
            store.save()
        } else {
            withAnimation(reduced ? nil : .interactiveSpring(response:0.19,dampingFraction:0.78)) {
                displacement = d
            }
        }
    }
}
