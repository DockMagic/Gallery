import SwiftUI

struct DotField {
    struct Dot {
        var id: String
        var point: CGPoint
    }
    var dots = [Dot]()
    init(_ rows: [Station], size: CGSize, zoom: CGFloat, shift: CGSize) {
        let items = rows.filter(\.mapped)
        let lat = items.map(\.latitude), lon = items.map(\.longitude)
        guard let south = lat.min(), let north = lat.max(), let west = lon.min(), let east = lon.max() else { return }
        let mid = (south+north)/2
        let flatten = max(0.01,cos(mid * .pi/180))
        let scale = zoom * min((size.width-20)/max(0.0001,(east-west)*flatten), (size.height-20)/max(0.0001,north-south))
        dots = items.map { row in
            let x = (row.longitude-(east+west)/2)*flatten*scale + size.width/2 + shift.width
            let y = (mid-row.latitude)*scale + size.height/2 + shift.height
            return Dot(id: row.id, point: CGPoint(x:x, y:y))
        }
    }
    func nearest(_ point: CGPoint) -> String? {
        var distance: CGFloat = 18
        var id: String?
        for dot in dots {
            let d = hypot(dot.point.x-point.x,dot.point.y-point.y)
            if d < distance { id = dot.id; distance = d }
        }
        return id
    }
}

struct StopMap: View {
    let rows: [Station]
    let saved: Set<String>
    @Binding var selection: String?
    @State private var zoom: CGFloat = 1
    @State private var pan = CGSize.zero
    @GestureState private var drag = CGSize.zero
    func constrain(_ size: CGSize, _ scale: CGFloat, _ shift: CGSize) -> CGSize {
        let x = size.width*(scale-1)/2, y = size.height*(scale-1)/2
        return CGSize(width: max(-x,min(x,shift.width)), height: max(-y,min(y,shift.height)))
    }
    var body: some View {
        GeometryReader { geo in
            let size = CGSize(width: geo.size.width-36, height: geo.size.height)
            let offset = constrain(size, zoom, CGSize(width: pan.width+drag.width,height: pan.height+drag.height))
            let field = DotField(rows, size: size, zoom: zoom, shift: offset)
            HStack(spacing: 6) {
                Canvas { g, bounds in
                    var grid = Path()
                    for x in stride(from: CGFloat(10), to: bounds.width, by: 20) {
                        for y in stride(from: CGFloat(10), to: bounds.height, by: 20) {
                            grid.addEllipse(in: CGRect(x:x-0.75,y:y-0.75,width:1.5,height:1.5))
                        }
                    }
                    g.fill(grid, with: .color(Ink.ink.opacity(0.18)))
                    func dot(_ d: DotField.Dot, _ r: CGFloat, _ color: Color) {
                        let box = CGRect(x:d.point.x-r,y:d.point.y-r,width:2*r,height:2*r)
                        g.fill(Path(ellipseIn: box), with: .color(color))
                    }
                    let radius: CGFloat = rows.count > 350 ? 1.8 : 3.2
                    for d in field.dots { dot(d, radius, Ink.teal) }
                    for d in field.dots where saved.contains(d.id) {
                        dot(d,5.5,Ink.white); dot(d,4,Ink.red)
                    }
                    if let focus = field.dots.first(where: { $0.id == selection }) {
                        dot(focus,8,Ink.ink); dot(focus,6,Ink.paper); dot(focus,4,Ink.red)
                    }
                }.background(Ink.pale).clipShape(RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
                .onTapGesture { p in selection = field.nearest(p) }
                .gesture(DragGesture(minimumDistance: 4).updating($drag) { move, state, _ in
                    state = move.translation
                }.onEnded { move in
                    pan = constrain(size, zoom, CGSize(width: pan.width+move.translation.width,height: pan.height+move.translation.height))
                })
                .accessibilityLabel("Station map. Select a dot to show its station first.")
                VStack(spacing: 6) {
                    ForEach([2,0,-2], id: \.self) { factor in
                        Button {
                            let next = factor == 0 ? 1 : min(128,max(1,zoom * (factor == 2 ? 2 : 0.5)))
                            let ratio = next/zoom
                            if factor == 2, let focus = field.dots.first(where: { $0.id == selection }) {
                                pan = constrain(size,next,CGSize(width:(pan.width+size.width/2-focus.point.x)*ratio,height:(pan.height+size.height/2-focus.point.y)*ratio))
                            } else {
                                pan = constrain(size,next,CGSize(width:pan.width*ratio,height:pan.height*ratio))
                            }
                            zoom = next
                        } label: {
                            Image(systemName: factor == 2 ? "plus" : factor == 0 ? "scope" : "minus")
                                .frame(width: 30,height: 30).background(Ink.white,in:RoundedRectangle(cornerRadius:6))
                        }.help(factor == 2 ? "Zoom in" : factor == 0 ? "Fit stations" : "Zoom out")
                    }
                }
            }
        }.frame(height: 108)
    }
}

struct SearchBox: View {
    var hint: String
    @Binding var query: String
    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: "magnifyingglass").foregroundStyle(Ink.teal)
            TextField("", text: $query, prompt: Text(hint).foregroundColor(Ink.ink.opacity(0.75)))
                .textFieldStyle(.plain).font(.system(size: 14)).accessibilityLabel(hint)
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark.circle.fill").frame(width: 23,height: 23) }.accessibilityLabel("Clear search")
            }
        }.padding(.horizontal, 9).frame(height: 34)
        .background(Ink.white, in: RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(Ink.teal, lineWidth: 1.5))
    }
}

struct Finder: View {
    @ObservedObject var model: Transit
    @State private var query = ""
    @State private var selection: String?
    var body: some View {
        let rows = model.stops.filter { matches($0.name,query) }
        let saved = Set(model.watch.saved.map(\.id))
        let focus = rows.first { $0.id == selection }
        let first = focus.map { [$0] + rows.filter { $0.id != selection } } ?? rows
        VStack(spacing: 7) {
            SearchBox(hint: "Search stations",query: $query)
            if rows.isEmpty {
                Text("No stations match your search.").padding(.top, 24)
                Spacer()
            } else {
                if rows.contains(where: \.mapped) {
                    StopMap(rows:rows, saved:saved,selection:$selection).id(query)
                    Text("Pick a dot to bring it to the top. Tap a row to save or remove.")
                        .font(.system(size: 12, weight: .medium))
                } else { Text("No coordinates available. Tap a row to save or remove.").font(.system(size: 12)) }
                ScrollView {
                    LazyVStack(spacing: 2) {
                        ForEach(first) { s in
                            Button {
                                model.change { $0.toggle(s) }
                            } label: {
                                HStack(spacing: 7) {
                                    Image(systemName: saved.contains(s.id) ? "checkmark.circle.fill" : "plus.circle")
                                        .foregroundStyle(saved.contains(s.id) ? Ink.rust : Ink.teal).font(.system(size: 18))
                                    Text(s.name).font(Ink.type(16)).fixedSize(horizontal:false,vertical:true).help(s.name)
                                    Spacer(minLength: 0)
                                    Text(s.counts).font(.system(size:12,weight:.semibold)).monospacedDigit().fixedSize()
                                }.padding(.horizontal,7).padding(.vertical, 6).frame(minHeight: 35)
                                .background(selection == s.id ? Ink.pale : Ink.white, in: RoundedRectangle(cornerRadius: 5))
                                .contentShape(Rectangle())
                            }
                        }
                    }.padding(.trailing, 5)
                }.id([selection ?? "",query])
            }
        }.onChange(of: query) { _, _ in selection = nil }
    }
}
