import SwiftUI
import DockMagicKit

struct RepoGarden: DockWidget {
    let id = "repo-garden"
    let name = "Repo Garden"
    let symbol = "leaf.fill"
    var refreshInterval: TimeInterval? { 3600 }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:524,height:574)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["First reading", "Full sill", "New planting", "Unknown name"] }
    func tile(_ c: TileContext) -> some View { RepoGardenTile(c:c) }
    func popup(_ c: PopupContext) -> some View { RepoGardenPopup(c:c) }
}

enum Showroom {
    static let now = Date(timeIntervalSince1970: 1783166400)
    static func sample(_ state: PreviewState?, _ example: String?) -> Garden {
        if state == .empty || state == .loading { return Garden() }
        var plants = [Plant]()
        for (i,id) in ["meadow/aster","meadow/marigold","grove/bluebell"].enumerated() {
            var p = Plant(id:id)
            p.issues = [12,3,7][i]
            p.forks = [186,55,13][i]
            p.release = ["v2.4.0","v1.3.1","v0.9"][i]
            p.commit = now.addingTimeInterval(-[7200,259200,5990000][i])
            let counts = [0,3,12,10,11,24,24,28,28,36,39,36,34,38,48,49,53,52,65,74,73,75,83,86]
            for j in counts.indices {
                _ = p.record([1248,486,128][i]-86+counts[j],at:now.addingTimeInterval(Double(j-23)*3600-240))
            }
            plants.append(p)
        }
        if example == "Full sill" {
            plants += [Plant(id:"meadow/fern")]
            plants[0] = Plant(id:"meadow/a-long-repository-name-with-many-words", history:plants[0].history.map { Reading(time:$0.time,stars:982250+$0.stars*2) }, forks:15435, issues:2151, commit:now)
            plants[0].release = "v4.2.1-autumn-release-with-long-tag"

        }
        if example == "New planting" || example == "Unknown name" {
            plants = [Plant(id:"meadow/fern")]
            if example == "Unknown name" { plants[0].warning = "Public repository not found" }
        }
        if example == "First reading" { plants = [plants[0]]; plants[0].history = [plants[0].history.last!] }
        if state == .failed { plants[0].warning = "Offline" }
        return Garden(pots:plants,selected:plants[0].id)
    }
}

enum Copy {
    static func fitted(_ text: String, limit: Int) -> String {
        guard text.count > limit else { return text }
        let end = limit/3
        return String(text.prefix(limit-end-1)) + "…" + String(text.suffix(end))
    }
    static func number(_ n: Int) -> String {
        n.formatted(.number.locale(Locale(identifier:"en_US")))
    }
    static func short(_ n: Int, digits: Int) -> String {
        if String(n).count <= digits { return String(n) }
        for (factor, suffix) in [(1000000000,"B"), (1000000,"M"), (1000,"K")] where n >= factor {
            let whole = n/factor
            let tenth = (n%factor)*10/factor
            if String(whole).count + 3 <= digits && tenth > 0 { return "\(whole).\(tenth)"+suffix }
            return "\(whole)"+suffix
        }
        return String(n)
    }
    static func since(_ then: Date, _ now: Date) -> String {
        let span = max(0,Int(now.timeIntervalSince(then)))
        if span < 60 { return "Just now" }
        if span < 3600 { return "\(span/60) min ago" }
        if span < 86400 { return span < 7200 ? "1 hour ago" : "\(span/3600) hours ago" }
        if span < 86400*30 { return span < 172800 ? "Yesterday" : "\(span/86400) days ago" }
        return stamp(then,pattern:"MMM d, yyyy")
    }
    static func stamp(_ d: Date, pattern: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier:"en_US_POSIX")
        f.dateFormat = pattern
        return f.string(from:d)
    }
}

struct RepoGardenTile: View {
    let c: TileContext
    @ObservedObject private var model = GardenModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let garden = c.isPreview ? Showroom.sample(c.previewState,c.previewExample) : model.garden
        let top = garden.top
        let waiting = c.isPreview ? c.previewState == .loading || c.previewExample == "New planting" : (!model.ready && model.notice.isEmpty || top == nil && !model.busy.isEmpty)
        let failed = top == nil && !waiting && (!garden.pots.isEmpty || (!c.isPreview && !model.ready))
        let size = c.size
        let h = size.height, w = size.width
        let roomy = w >= h*1.65
        let slim = !roomy && h < 46
        let margin = max(4,h*0.07)
        let artWidth = roomy ? h*0.77 : 0
        let width = w - 2*margin - artWidth
        let label = waiting ? "Loading" : failed ? "Check" : "Plant"
        let shape = RoundedRectangle(cornerRadius:h*0.22,style:.continuous)
        let focus = c.isPopupOpen || c.isHovered
        ZStack {
            shape.fill(LinearGradient(colors:[Color(c.isPressed ? 0xd7cc9d : 0xfff7d9),Color(focus ? 0xffdea8 : 0xf5d596)],startPoint:.top,endPoint:.bottom))
            shape.strokeBorder(focus ? Color.pine : Color(0xae6b41,0.4),lineWidth:c.isPopupOpen ? 2.5 : (focus ? 1.5 : 0.7))
            let sideFont = min(22,max(13,h*0.27))
            let layout = roomy ? AnyLayout(HStackLayout(spacing:0)) : AnyLayout(VStackLayout(spacing:0))
            layout {
                if !slim {
                    DMAnimation(c,fps:8) { seconds in
                        Specimen(plant:top,seconds:seconds,age:reduced ? nil : top.flatMap { model.flashes[$0.id] }.map { -$0.timeIntervalSinceNow },
                                 seedling:true,now:c.isPreview ? Showroom.now : Date())
                    }
                    .frame(width:roomy ? artWidth : width,height:h-2*margin-(roomy ? 0 : sideFont*1.24))
                }
                if let top {
                    let showTitle = roomy && h >= 45
                    let number = Copy.short(top.stars,digits:width > 65 ? 5 : width >= 40 ? 4 : 3)
                    let showStar = width >= 12+Double(number.count)*6.3
                    let maxFont = roomy ? h*(showTitle ? 0.43 : 0.52) : (slim ? h*0.53 : sideFont)
                    let fs = min(maxFont,max(10.5,(width-1)/(Double(number.count)*0.65+(showStar ? 1.0 : 0))))
                    VStack(spacing:0) {
                        if showTitle {
                            Text(top.name).font(.system(size:max(11,h*0.225),weight:.semibold,design:.rounded))
                                .truncationMode(.middle)
                        }
                        HStack(spacing:1) {
                            if showStar {
                                Image(systemName:top.warning == nil ? "star.fill" : "exclamationmark.triangle.fill")
                                    .font(.system(size:max(10,fs*0.72))).foregroundStyle(Color(0xb56416))
                            }
                            Text(number).font(.system(size:fs,weight:.bold,design:.rounded)).monospacedDigit()
                        }
                    }.frame(width:width)
                } else if slim && width < 40 {
                    Image(systemName:waiting ? "hourglass" : failed ? "exclamationmark.triangle.fill" : "leaf.fill")
                        .font(.system(size:h*0.56,weight:.medium))
                } else {
                    VStack(spacing:0) {
                        if roomy && h > 44 {
                            Text("Repo Garden").font(.system(size:h*0.23,weight:.medium,design:.serif))
                        }
                        Text(roomy && h >= 40 && !waiting && !failed ? "Plant a repo" : label)
                            .font(.system(size:roomy ? max(11,h*0.30) : max(10.3,min(sideFont,width/(waiting ? 4.15 : 2.85))),weight:.bold,design:.rounded))
                    }.frame(width:width)
                }
            }.foregroundStyle(Color.ink)
        }
        .frame(width:w,height:h)
        .scaleEffect(c.isPressed ? 0.94 : 0.98)
        .tileValue(top.map { "\($0.id), \($0.stars) stars" } ?? label)
    }
}
