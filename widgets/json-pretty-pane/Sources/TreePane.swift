import SwiftUI

struct Tool: View {
    let title: String
    let icon: String
    var primary = false
    var compact = false
    let action: () -> Void
    @State private var over = false
    @Environment(\.isEnabled) private var enabled
    var body: some View {
        Button(action:action) {
            HStack(spacing:5) {
                Image(systemName:icon).font(.system(size:13,weight:.semibold))
                if !compact { Text(title).font(.system(size:12,weight:.semibold)) }
            }
            .padding(.horizontal,compact ? 6 : 10)
            .frame(minWidth:26,minHeight:primary ? 31 : 27)
            .background(primary ? .white.opacity(over ? 0.86 : 1) : .white.opacity(over ? 0.24 : 0.09),in:RoundedRectangle(cornerRadius:6))
            .foregroundStyle(primary ? Ink.deep : .white)
            .contentShape(Rectangle())
        }.buttonStyle(.plain).help(title).accessibilityLabel(title)
        .opacity(enabled ? 1 : 0.45).onHover { over = $0 }
    }
}

struct DraftLabel: View {
    let text: String
    init(_ text:String) { self.text = text }
    var body: some View {
        Text(text.uppercased()).font(Ink.mono(12,.bold)).tracking(1.4).fixedSize()
    }
}

struct TreePane: View {
    @ObservedObject var model: FolderModel
    var preview: Bool
    @State var query = ""
    @State private var closed = Set<Int>()
    @State private var copyPath = false
    @State private var drawFrom: Int?
    @Environment(\.accessibilityReduceMotion) private var reduce


    var body: some View {
        let doc = model.document
        VStack(spacing:0) {
            HStack(spacing:6) {
                DraftLabel("Tree")
                Spacer(minLength:2)
                Tool(title:"Expand all",icon:"arrow.up.and.down",compact:true) {
                    drawFrom = 0
                    closed.removeAll()
                }.disabled(!query.isEmpty || closed.isEmpty)
                Tool(title:"Collapse all",icon:"arrow.down.and.line.horizontal.and.arrow.up",compact:true) {
                    drawFrom = nil
                    closed = Set(doc.nodes.filter(\.group).map(\.id))
                }.disabled(!query.isEmpty || doc.nodes.first?.group != true)
            }.padding(.horizontal,10).frame(height:42).background(Ink.paper)
            HStack(spacing:7) {
                Image(systemName:"magnifyingglass").foregroundStyle(Ink.faint)
                TextField("Search keys and values",text:$query,prompt:Text("Search keys and values").foregroundColor(Ink.faint))
                    .textFieldStyle(.plain).font(.system(size:13))
                if !query.isEmpty {
                    Button { query = "" } label: {
                        Image(systemName:"xmark.circle.fill").frame(width:22,height:22)
                    }.buttonStyle(.plain).accessibilityLabel("Clear search")
                }
            }.padding(.horizontal,9).frame(height:31).background(Ink.deep,in:RoundedRectangle(cornerRadius:6)).padding(9)
            let rows = doc.rows(closed:closed,query:query)
            if rows.isEmpty {
                VStack(spacing:8) {
                    Image(systemName:"magnifyingglass").font(.system(size:24))
                    Text("No matching keys or values").font(.system(size:13))
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:0) {
                        ForEach(rows,id:\.self) { id in
                            let node = doc.nodes[id]
                            let expanded = !query.isEmpty || !closed.contains(id)
                            let animate = drawFrom.map { doc.nodes.indices.contains($0) && id > $0 && id < doc.nodes[$0].end } ?? false
                            TreeRow(node:node, trunks:doc.trunks(node), expanded:expanded, searching:!query.isEmpty, pathMode:copyPath,
                                    animate:animate && !reduce && !preview,
                                    toggle:{
                                if expanded { drawFrom = nil; closed.insert(id) }
                                else { drawFrom = id; closed.remove(id) }
                            }, copy:{
                                model.copy(copyPath ? doc.path(node) : doc.value(node),what:copyPath ? "Path" : "Value")
                            })
                        }
                    }.padding(.horizontal,8).padding(.bottom,6)
                }.id(query)
            }
            Ink.line.frame(height:1)
            HStack(spacing:8) {
                Text("Click to copy").font(.system(size:12,weight:.medium)).foregroundStyle(Ink.faint)
                Spacer(minLength:0)
                HStack(spacing:0) {
                    ForEach([false,true],id:\.self) { path in
                        Button { copyPath = path } label: {
                            Text(path ? "Path" : "Value").font(.system(size:12,weight:.semibold))
                                .frame(width:52,height:24)
                                .foregroundStyle(path == copyPath ? Ink.deep : .white)
                                .background(path == copyPath ? Ink.faint : .clear,in:RoundedRectangle(cornerRadius:5))
                        }.buttonStyle(.plain)
                    }
                }.padding(2).background(Ink.deep,in:RoundedRectangle(cornerRadius:7))
            }.padding(.horizontal,10).frame(height:44)
        }.panel()
    }
}

struct TreeRow: View {
    let node: Branch
    let trunks: Set<Int>
    let expanded: Bool
    let searching: Bool
    let pathMode: Bool
    let animate: Bool
    let toggle: () -> Void
    let copy: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var progress: CGFloat = 0
    @State private var over = false
    var hint: String { "\(pathMode ? "Copy path" : "Copy value") · \(node.label.prefix(120))  \(node.display.prefix(200))" }
    var accent: Color {
        switch node.kind {
        case .string: Ink.mint
        case .number: Ink.gold
        case .boolean: Color(red:1,green:0.8,blue:0.97)
        case .null: Ink.coral
        default: Ink.faint
        }
    }
    var body: some View {
        let depth = min(6,node.depth)
        HStack(spacing:0) {
            if depth > 0 {
                GeometryReader { g in
                    Path { p in
                        for k in 0..<depth {
                            let x = CGFloat(k)*15+10
                            let near = k == depth-1
                            if !near && !trunks.contains(k) { continue }
                            p.move(to:CGPoint(x:x,y:0))
                            p.addLine(to:CGPoint(x:x,y:near && node.last ? g.size.height/2 : g.size.height))
                            if near {
                                p.move(to:CGPoint(x:x,y:g.size.height/2))
                                p.addLine(to:CGPoint(x:x+7,y:g.size.height/2))
                            }
                        }
                    }
                    .trim(from:0,to:animate ? progress : 1)
                    .stroke(Ink.faint.opacity(0.55),lineWidth:1)
                }.frame(width:CGFloat(depth)*15+3)
            }
            if node.group && node.count > 0 {
                Button(action:toggle) {
                    Image(systemName:"chevron.right").font(.system(size:11,weight:.bold))
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                        .animation(reduce ? nil : .easeInOut(duration:0.2),value:expanded).frame(width:20,height:24).contentShape(Rectangle())
                }.buttonStyle(.plain).disabled(searching)
                    .accessibilityLabel((expanded ? "Collapse " : "Expand ") + node.label)
            } else {
                Circle().fill(accent).frame(width:5,height:5).frame(width:16)
            }
            Button(action:copy) {
                HStack(alignment:.firstTextBaseline,spacing:5) {
                    Text(verbatim:node.label.isEmpty ? "\"\"" : node.label)
                        .foregroundStyle(.white).lineLimit(2)
                    Spacer(minLength:0)
                    Text(verbatim:node.display).foregroundStyle(accent).lineLimit(2)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth:node.group ? 75 : 120,alignment:.trailing)
                }.font(Ink.mono(12,.medium)).padding(.horizontal,4).padding(.vertical,4)
                    .frame(maxWidth:.infinity,minHeight:25)
                    .background(.white.opacity(over ? 0.15 : 0),in:RoundedRectangle(cornerRadius:4))
                    .contentShape(Rectangle())
            }.buttonStyle(.plain).onHover { over = $0 }
                .help(hint)
        }
        .onAppear {
            if animate { withAnimation(.easeInOut(duration:0.34)) { progress = 1 } }
            else { progress = 1 }
        }
    }
}

extension View {
    func panel() -> some View {
        self.background(Ink.panel)
            .clipShape(RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Ink.line,lineWidth:1))
    }
}
