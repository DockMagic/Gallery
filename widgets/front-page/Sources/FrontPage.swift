import DockMagicKit
import SwiftUI

let paper = Color(red:0.966,green:0.931,blue:0.836)
let ink = Color(red:0.126,green:0.114,blue:0.09)
let rust = Color(red:0.60,green:0.145,blue:0.084)

struct FrontPage: DockWidget {
    let id = "front-page"
    let name = "Front Page"
    let symbol = "newspaper"
    var handlesGlyphTier: Bool { true }
    var refreshInterval: TimeInterval? { 900 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Saved"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:680,height:570)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { FrontPageTile(c:c) }
    func popup(_ c: PopupContext) -> some View { FrontPagePopup(c:c) }
}

struct Corner: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to:CGPoint(x:r.minX,y:r.minY))
            p.addLine(to:CGPoint(x:r.maxX,y:r.maxY))
            p.addLine(to:CGPoint(x:r.minX,y:r.maxY))
            p.closeSubpath()
        }
    }
}

struct FrontPageTile: View {
    let c: TileContext
    @ObservedObject var press = Press.shared
    var body: some View {
        let d = min(c.size.width,c.size.height)
        let w = min(c.size.width*0.92,d*1.13)
        let h = min(c.size.height*0.91,d*1.06)
        let tiny = c.tier == .glyph
        let fail = c.isPreview ? c.previewState == .failed : press.failed.contains(.top)
        let score = c.isPreview ? (c.previewState == .sample ? "374" : nil) : press.pages[.top]?.stories.first?.points
        ZStack {
            RoundedRectangle(cornerRadius:d*0.06).fill(Color(red:0.69,green:0.61,blue:0.47))
                .offset(x:-d*0.026,y:d*0.04)
            VStack(spacing:h*0.035) {
                Rectangle().fill(rust).frame(height:h*0.065)
                if c.tier == .full {
                    Text("NEWS").tracking(w*0.02).font(.custom("Georgia-Bold",size:w*0.14)).minimumScaleFactor(0.6)
                    Rectangle().frame(height:1)
                }
                Text(verbatim:score ?? (fail ? "!" : "—"))
                    .font(.custom("TimesNewRomanPS-BoldMT",size:d*(tiny ? 0.51 : 0.46)))
                    .minimumScaleFactor(0.52).lineLimit(1)
                HStack(spacing:d*0.04) {
                    ForEach(0..<3) { _ in
                        VStack(spacing:d*0.028) {
                            ForEach(0..<(tiny ? 1 : 3),id: \.self) { _ in Rectangle().frame(height:d*0.023) }
                        }
                    }
                }.opacity(0.75)
            }.foregroundStyle(fail ? rust : ink).padding(.horizontal,w*0.075)
            .frame(width:w,height:h)
            .background(paper)
            .mask(Rectangle().overlay(alignment:.topTrailing) {
                Corner().rotation(.degrees(180)).frame(width:d*0.18,height:d*0.18).blendMode(.destinationOut)
            }.compositingGroup())
            .overlay(alignment:.topTrailing) {
                Corner().fill(Color(red:0.81,green:0.72,blue:0.55)).frame(width:d*0.18,height:d*0.18)
            }
        }.frame(width:w,height:h)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .tileValue(score.map { $0 + " points" } ?? "No score")
        .task { if !c.isPreview { await press.load(.top) } }
    }
}

struct Turn: ViewModifier {
    var amount: Double
    let edge: UnitPoint
    func body(content: Content) -> some View {
        content.overlay(LinearGradient(colors:[.clear,ink.opacity(0.23*abs(amount)),.white.opacity(0.45*abs(amount))],startPoint:.leading,endPoint:.trailing).allowsHitTesting(false))
            .rotation3DEffect(.degrees(amount*87),axis:(0,1,0),anchor:edge,perspective:0.32)
            .opacity(1-abs(amount))
    }
}

private struct InkPress: ViewModifier {
    let startAfter: Date
    @State private var sharp = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(sharp ? 1 : 1.04)
            .blur(radius: sharp ? 0 : 1.2)
            .opacity(sharp ? 1 : 0.72)
            .task {
                // Let the incoming sheet settle before printing the headline.
                let delay = min(0.42, max(0.03, startAfter.timeIntervalSinceNow))
                do { try await Task.sleep(for: .seconds(delay)) }
                catch { return }
                withAnimation(.easeOut(duration: 0.30)) { sharp = true }
            }
    }
}

struct FrontPagePopup: View {
    let c: PopupContext
    @ObservedObject var press = Press.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var tab = SectionName.top
    @State private var turnEnds = Date.distantPast
    @State private var forward = true
    var section: SectionName { c.previewExample == "Saved" ? .saved : tab }
    var edition: Edition? {
        if c.isPreview {
            guard c.previewState == .sample else { return nil }
            let titles = ["The last printing press in town gets a second life","A pocket atlas of the night sky, drawn by hand","Inside the workshop where broken clocks learn to tick again","How to build a radio from a pencil","An archive of forgotten train routes","The curious geometry of a soap bubble","Why our oldest trees grow in pairs","Making music with a roomful of relays","A field guide to the sounds of ice"]
            return Edition(stories:titles.enumerated().map { i,t in Story(id:i,title:t,score:374-i*39,comments:236/(i+1),link:i == 2 ? nil : "https://example.org") },date:Date(timeIntervalSince1970:1780315200))
        }
        if section == .saved { return Edition(stories:press.saved.stories,date:Date()) }
        return press.pages[section]
    }
    var failed: Bool { c.isPreview ? c.previewState == .failed : press.failed.contains(section) }
    var rule: some View { Rectangle().frame(height:1) }
    var body: some View {
        let page = edition
        VStack(spacing:0) {
            HStack {
                Text("THE DAILY\nEDITION").tracking(1.6)
                Spacer()
                Text("Front Page").font(.custom("Georgia-Bold",size:50)).tracking(-2)
                Spacer()
                Text(page?.stamp("EEEE\nMMM d, yyyy").uppercased() ?? "LATEST\nEDITION").multilineTextAlignment(.trailing).frame(width:102,alignment:.trailing)
            }.font(.custom("Georgia-Bold",size:11)).frame(height:68)
            Rectangle().frame(height:3).padding(.bottom,2)
            rule
            HStack(spacing:0) {
                ForEach(SectionName.allCases,id:\.self) { k in
                    Button {
                        guard k != tab else { return }
                        let all = SectionName.allCases
                        forward = (all.firstIndex(of:k) ?? 0) > (all.firstIndex(of:tab) ?? 0)
                        turnEnds = reduce ? .distantPast : Date().addingTimeInterval(0.42)
                        withAnimation(reduce ? nil : .easeInOut(duration:0.42)) { tab = k }
                    } label: {
                        HStack(spacing:6) {
                            if k == .saved { Image(systemName:"bookmark.fill").font(.system(size:11)) }
                            Text(k.rawValue).font(.custom("Georgia-Bold",size:15))
                        }.frame(maxWidth:.infinity).frame(height:33)
                        .foregroundStyle(section == k ? paper : ink)
                        .background(section == k ? rust : Color.clear).contentShape(Rectangle())
                    }
                }
            }
            rule
            Group {
                if let stories = page?.stories, !stories.isEmpty {
                    columns(stories)
                } else {
                    VStack(spacing:12) {
                        Image(systemName:failed ? "wifi.exclamationmark" : "newspaper").font(.system(size:32)).foregroundStyle(rust)
                        Text(failed ? "The edition could not be delivered" : section == .saved ? "Your reading list is empty" : c.previewState == .empty ? "No stories yet" : "Fetching the latest edition…").font(.custom("Georgia-Bold",size:24))
                        if section == .saved { Text("Use the bookmark beside a story to keep it here.") }
                        else if failed || c.previewState == .empty { retry }
                    }
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
            .id(section)
            .transition(.asymmetric(
                insertion:.modifier(active:Turn(amount:forward ? 1 : -1,edge:forward ? .trailing : .leading),identity:Turn(amount:0,edge:forward ? .trailing : .leading)),
                removal:.modifier(active:Turn(amount:forward ? -1 : 1,edge:forward ? .leading : .trailing),identity:Turn(amount:0,edge:forward ? .leading : .trailing))))
            .padding(.vertical,12).clipped()
            rule
            HStack {
                Text(press.notice.isEmpty ? (section == .saved ? "Saved on this Mac" : "For articles, follow the title above the comments.") : press.notice)
                Spacer()
                if failed && page != nil && press.notice.isEmpty { Text("Last good copy").foregroundStyle(rust); retry }
                if section != .saved, let page { Text(page.stamp("MMM d · HH:mm")) }
            }.font(.custom("Georgia-Italic",size:12)).frame(height:26)
        }.font(.custom("Georgia",size:14)).buttonStyle(.plain).foregroundStyle(ink)
        .padding(.horizontal,20).padding(.top,8).padding(.bottom,10)
        .background(paper)
        .task(id:section) { if !c.isPreview { await press.load(section) } }
    }
    var retry: some View {
        Button("Try again") { Task { await press.load(section) } }.foregroundStyle(rust).disabled(press.busy.contains(section))
    }
    func columns(_ stories:[Story]) -> some View {
        HStack(alignment:.top,spacing:14) {
            ScrollView {
                VStack(spacing:12) {
                    Text(section == .saved ? "✦   CLIPPINGS   ✦" : "✦   LEAD STORY   ✦").tracking(2).font(.custom("Georgia-Bold",size:11)).foregroundStyle(rust)
                    ForEach(Array(stories.prefix(3))) { s in
                        if s.id != stories.first?.id { rule }
                        row(s, size:s.id == stories.first?.id ? 33 : 21)
                    }
                }.padding(.horizontal,3)
            }.frame(width:stories.count > 3 ? 365 : nil)
            if stories.count > 3 {
                Rectangle().frame(width:1)
                ScrollView {
                    VStack(spacing:8) {
                        Text(section == .saved ? "MORE CLIPPINGS" : "IN BRIEF").tracking(2).font(.custom("Georgia-Bold",size:12)).frame(maxWidth:.infinity).padding(.vertical,4).foregroundStyle(paper).background(ink)
                        ForEach(Array(stories.dropFirst(3))) { s in
                            row(s,size:15)
                            if s.id != stories.last?.id { rule.opacity(0.4) }
                        }
                    }.padding(.horizontal,3)
                }
            }
        }.scrollIndicators(.automatic)
    }
    func row(_ s:Story,size:CGFloat) -> some View {
        let marked = c.isPreview ? section == .saved || s.id == 1 : press.saved.contains(s)
        return VStack(alignment:.leading,spacing:3) {
            Button { Task { await press.open(s,article:true) } } label: {
                let headline = Text(verbatim:s.title).font(.custom("Georgia-Bold",size:size))
                    .multilineTextAlignment(size > 25 ? .center : .leading)
                    .fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:size > 25 ? .center : .leading)
                    .padding(.horizontal, size > 25 ? 10 : 0)
                if size > 25 && !reduce && !c.isPreview {
                    headline.modifier(InkPress(startAfter:turnEnds))
                        .id(press.pages[section]?.date)
                } else {
                    headline
                }
            }.help(s.link == nil ? "Open story" : "Open article via the title above the comments if direct access is unavailable")
            HStack(spacing:6) {
                Text("\(s.score) pts").font(.custom("Georgia-Bold",size:12))
                Text("·")
                Button("\(s.comments) comments") { Task { await press.open(s,article:false) } }.foregroundStyle(rust)
                Spacer(minLength:0)
                if let link = s.link {
                    Button { Task { do { try await DM.copy(link); press.notice = "Article link copied." } catch { press.notice = "Could not copy the link." } } } label: {
                        Image(systemName:"link").frame(width:20,height:21)
                    }.help("Copy article link").accessibilityLabel("Copy article link")
                }
                Button { Task { await press.save(s) } } label: {
                    Image(systemName:marked ? "bookmark.fill" : "bookmark").frame(width:20,height:21)
                }.foregroundStyle(marked ? rust : ink).help(marked ? "Remove from Saved" : "Save for later").accessibilityLabel(marked ? "Remove from Saved" : "Save for later")
            }.font(.custom("Georgia",size:12))
        }
    }
}
