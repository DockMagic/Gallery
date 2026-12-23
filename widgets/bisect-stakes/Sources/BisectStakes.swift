import DockMagicKit
import SwiftUI

struct BisectStakes: DockWidget {
    let id = "bisect-stakes"
    let name = "Bisect Stakes"
    let symbol = "flag.fill"
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var handlesGlyphTier:Bool {true}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Found","Large hunt"]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:480,height:474)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View {StakeTile(c:c)}
    func popup(_ c:PopupContext)->some View {Survey(c:c)}
}
extension Search {
    var caption:String {checks == 1 ? "1 check left":"\(checks) checks left"}
}
struct StakeTile:View {
    let c:TileContext
    @ObservedObject var model = Journal.shared
    var body:some View {
        let book = c.isPreview ? Book.sample(c.previewState,c.previewExample):model.book
        let s = book.hunt?.range
        let failed = c.isPreview ? c.previewState == .failed:model.failed || model.unsaved
        let loading = c.isPreview ? c.previewState == .loading:!model.ready
        let status = failed ? "Retry":loading ? "Wait":s == nil ? "Start":s?.done == true ? "Found":""
        let w = c.size.width, h = c.size.height
        let tiny = w<55
        let stack = w<h*1.65 && !tiny
        let cap = max(1,Int((stack ? w:w*0.49)/11)-1)
        let extra = max(0,(s?.total ?? 0)-cap)
        let focus = s?.next ?? 0
        let relative = Double(focus)/Double(max(1,(s?.total ?? 1)-1))
        let slot = Int((relative*Double(cap-1)).rounded())
        let start = max(0,min(extra,focus-slot))
        let pic = Field(search:s,start:start,capacity:cap)
        let name = status == "Found" ? book.hunt?.label(focus):nil
        let unit = s?.checks == 1 ? "check":"checks"
        let info = VStack(spacing:0){
            if h>=54 && !stack && w>=145 && name == nil {
                Text(w<180 ? "Bisect":"Bisect Stakes").font(.system(size:min(15,max(10,w*0.059),h*0.185),weight:.bold)).foregroundStyle(gold)
            }
            if status.isEmpty, let s {
                if stack {
                    HStack(spacing:3){
                        Text("\(s.checks)").font(.system(size:min(h*0.27,w*0.24),weight:.heavy))
                        Text(unit).font(.system(size:10,weight:.bold).width(.condensed))
                    }
                } else {
                    Text("\(s.checks)").font(.system(size:min(h*0.42,w*0.29),weight:.heavy))
                    Text(w>=125 ? unit+" left":unit).font(.system(size:max(10,min(14,w*0.079+1.5,h*0.19)),weight:.semibold))
                }
            } else if let name, c.tier == .full {
                Text("Found").font(.system(size:stack ? 10:min(15,h*0.22),weight:.bold)).foregroundStyle(gold)
                Text(verbatim:name).font(.system(size:stack ? 12:min(18,h*0.24),weight:.bold,design:.rounded))
                    .minimumScaleFactor(stack ? 0.84:0.8).truncationMode(.middle)
                    .frame(width:(stack ? w:w*0.49)-6)
            } else {
                Text(status).font(.system(size:min(15,max(10,w*0.14),h*0.33+1),weight:.bold))
            }
        }.foregroundStyle(paper).lineLimit(1).fixedSize()
        Group {
            if tiny {
                VStack(spacing:0){
                    HStack(spacing:0){
                        pic
                        if status.isEmpty, let s {
                            Text("\(s.checks)").font(.system(size:min(15,max(11,h*0.46)),weight:.heavy).width(.condensed))
                                .foregroundStyle(paper).frame(width:w*0.47)
                        }
                    }
                    Text(status.isEmpty ? unit:(status == "Found" ? "Done":status))
                        .font(.system(size:10,weight:.bold).width(.condensed)).foregroundStyle(paper)
                        .frame(height:11)
                }
            } else if stack {
                VStack(spacing:0){pic; info.padding(.bottom,2)}
            } else {
                HStack(spacing:0){
                    pic
                    info.frame(width:w*0.49)
                }
            }
        }
        .frame(width:w,height:h)
        .background(c.isPressed ? Color.black:c.isPopupOpen ? Color(ink:0x704028):c.isHovered ? Color(ink:0x295950):dark)
        .clipShape(RoundedRectangle(cornerRadius:min(12,h*0.18)))
        .overlay(RoundedRectangle(cornerRadius:min(12,h*0.18)).strokeBorder(c.isPopupOpen ? gold:paper.opacity(c.isHovered ? 0.9:0.22),lineWidth:c.isPressed ? 3:1))
        .tileValue("Bisect Stakes, "+(status.isEmpty ? s?.caption ?? "":name.map{"Found "+$0} ?? status))
    }
}

struct Tag:ButtonStyle {
    var tint:Color?
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold))
            .padding(.horizontal,12).frame(height:32)
            .foregroundStyle(tint == nil ? paper:dark)
            .background(RoundedRectangle(cornerRadius:7).fill(tint ?? Color(ink:0x28504a))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(paper.opacity(0.23)))
                .shadow(color:.black.opacity(0.35),radius:1,y:2))
            .opacity(enabled ? (configuration.isPressed ? 0.65:1):0.45)
    }
}
struct Survey:View {
    let c:PopupContext
    @ObservedObject var model = Journal.shared
    @State private var page:Int?
    @State private var deleting = false
    @State private var copied = false
    @State private var copyFailed = false
    var book:Book {c.isPreview ? Book.sample(c.previewState,c.previewExample):model.book}
    var failed:Bool {c.isPreview ? c.previewState == .failed:model.failed}
    var loading:Bool {c.isPreview ? c.previewState == .loading:!model.ready}
    func save(_ b:Book){
        page = nil
        copied = false
        deleting = false
        model.update(b)
    }
    var body:some View {
        let h = book.hunt
        let s = book.draft == nil ? h?.range:nil
        let first = min(page ?? ((s?.next ?? 0)/13*13),max(0,(s?.total ?? 1)-1))
        VStack(spacing:0){
            HStack {
                Text("Bisect Stakes").font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                if let s {Text(s.done ? "Located":s.caption).bold().foregroundStyle(gold)}
                else if !failed && !loading {Text(h == nil ? "New hunt":"Edit hunt").foregroundStyle(gold)}
            }.padding(.horizontal,20).frame(height:54)
            Field(search:s,start:first,capacity:13,overview:true).frame(height:s == nil && !failed && !loading ? 112:198)
            VStack(alignment:.leading,spacing:11){
                if failed || loading {
                    Text(failed ? "Couldn’t read the field notes":"Reading field notes").font(.title3.bold())
                    Text(failed ? "Your saved data is untouched. Try opening it again.":"Restoring your hunt from local storage.")
                    if failed {Button("Retry"){model.load()}.buttonStyle(Tag(tint:gold))}
                } else if let draft = book.draft {
                    setup(draft)
                } else if let s, let h {
                    actions(h,s,first)
                }
                if model.unsaved {
                    Button("Changes not saved · Retry"){model.flush()}.buttonStyle(Tag(tint:gold))
                } else if model.full { Text("Change too large to save. Shorten the input or undo a step.").foregroundStyle(gold) }
            }.padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
        }.frame(width:480,height:474).foregroundStyle(paper)
        .font(.system(size:13,weight:.medium))
        .background(LinearGradient(colors:[dark,Color(ink:0x173f38),dark],startPoint:.topLeading,endPoint:.bottomTrailing))
        .buttonStyle(Tag())
    }
    func binding(_ key:WritableKeyPath<Hunt,String>)->Binding<String>{
        Binding(get:{book.draft?[keyPath:key] ?? ""},set:{value in
            var b = book
            b.draft?[keyPath:key] = value
            model.update(b)
        })
    }
    func setup(_ d:Hunt)->some View {
        let changed = book.hunt.map{$0.total != d.total} ?? false
        return VStack(alignment:.leading,spacing:9){
            HStack {
                Text("Builds strictly between good and bad").bold()
                Spacer()
                TextField("Count",text:binding(\.count)).textFieldStyle(.plain).padding(8).frame(width:120).background(paper,in:RoundedRectangle(cornerRadius:6)).foregroundStyle(dark).colorScheme(.light)
            }
            Text("Names (optional) · One per line, oldest first. Include the first bad build last. Leave a line blank for a numbered stake.").fixedSize(horizontal:false,vertical:true)
            TextEditor(text:binding(\.names)).font(.system(size:13,design:.monospaced)).scrollContentBackground(.hidden).padding(6).frame(height:92).background(paper,in:RoundedRectangle(cornerRadius:7)).foregroundStyle(dark).colorScheme(.light)
            Text(d.total.map{ $0 == 1 && d.valid ? "1 candidate · No checks needed" : d.valid ? "\(String($0)) candidates including the first bad build":"Too many names for \(String($0)) candidates." } ?? "Enter a whole number. Use 0 for adjacent builds.").foregroundStyle(gold)
            HStack {
                if book.hunt != nil {Button("Cancel"){save(Book(hunt:book.hunt,draft:nil))}}
                else {Button("Clear"){save(Book())}.disabled(d == Hunt())}
                Spacer()
                Button(changed ? "Restart and clear checks":book.hunt == nil ? "Start hunt":"Save names"){
                    var h = d
                    if !changed {h.moves = book.hunt?.moves ?? []}
                    save(Book(hunt:h,draft:nil))
                }.buttonStyle(Tag(tint:gold)).disabled(!d.valid)
            }
        }
    }
    func actions(_ h:Hunt,_ s:Search,_ first:Int)->some View {
        let last = first + min(13,s.total-first)
        let i = s.next
        func record(_ v:Verdict){
            var next = h
            next.moves.append(v)
            save(Book(hunt:next,draft:nil))
        }
        return VStack(alignment:.leading,spacing:9){
            HStack {
                Text("\(String(s.remaining)) \(s.remaining == 1 ? "build":"builds") left of \(String(s.total))").font(.system(size:s.total>999999999 ? 10:13)).fixedSize(horizontal:false,vertical:true).foregroundStyle(gold)
                Spacer()
                if s.total>13 {
                    Button("‹"){page = max(0,first-13)}.disabled(first==0).accessibilityLabel("Previous stakes")
                    Button(first<=i && i<last ? (s.total>999999 ? "Flag":"\(String(first+1))–\(String(last))"):"Show flag"){page = nil}.disabled(first<=i && i<last)
                    Button("›"){page = last}.disabled(last==s.total).accessibilityLabel("Next stakes")
                }
            }
            Text(s.done ? "FIRST BAD BUILD":s.revisit ? "RETEST SKIPPED STAKE \(String(i+1))":"TEST STAKE \(String(i+1))").font(.caption.bold()).tracking(1.2)
            ScrollView(.horizontal,showsIndicators:false){Text(verbatim:h.label(i)).font(.system(size:21,weight:.bold,design:.monospaced)).fixedSize()}.frame(height:29).id(i)
            HStack {
                if deleting {
                    Text("Delete this hunt and its history?")
                    Spacer()
                    Button("Keep"){deleting = false}
                    Button("Delete"){save(Book())}.buttonStyle(Tag(tint:gold))
                } else if s.done {
                    Button(copied ? "Copied":copyFailed ? "Copy failed · Retry":"Copy name"){Task {do {try await DM.copy(h.label(i));copied = true} catch {copyFailed = true}}}.buttonStyle(Tag(tint:gold))
                } else {
                    Button("Good"){record(.good)}.buttonStyle(Tag(tint:Color(ink:0xa7df91)))
                    Button("Bad"){record(.bad)}.buttonStyle(Tag(tint:Color(ink:0xff926f)))
                    Button("Skip"){record(.skip)}.disabled(s.revisit)
                    if !s.skipped.isEmpty {Text("Blue bands mark skips").font(.caption)}
                }
            }
            if !deleting {
                HStack {
                    Button("Undo"){
                        var old = h
                        _ = old.moves.popLast()
                        save(Book(hunt:old,draft:nil))
                    }.disabled(h.moves.isEmpty)
                    Spacer()
                    Button("Edit"){save(Book(hunt:h,draft:Hunt(count:h.count,names:h.names)))}
                    Button("Delete"){deleting = true}
                }.padding(.top,4)
            }
        }
    }
}
