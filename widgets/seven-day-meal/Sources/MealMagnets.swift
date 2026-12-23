import SwiftUI
import AppKit
import DockMagicKit

struct MealMagnets: DockWidget {
    let id = "meal-magnets"
    let name = "Meal Magnets"
    let symbol = "fork.knife"
    var tileWidth: TileWidth { .extraWide }
    var handlesGlyphTier: Bool { true }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["New dish", "Long name"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width:712,height:606)
        return PopupSizing(preferred:size,min:size,max:size)
    }

    func tile(_ c: TileContext) -> some View { MealTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Fridge(c:c) }
}

func fixtureDate() -> Date {
    Calendar.current.date(from: DateComponents(year:2026,month:6,day:10,hour:12))!
}

// Prefer complete words to an ellipsis when space is tight.
func tileName(_ name: String, width: CGFloat, twoLines: Bool) -> String {
    let font = NSFont.systemFont(ofSize:10.5,weight:.heavy)
    let words = name.split(separator:" ").map(String.init)
    func fits(_ text: String) -> Bool {
        (text as NSString).size(withAttributes:[.font:font]).width <= width
    }
    if fits(name) { return name }
    if twoLines {
        for split in 1..<max(1,words.count) {
            if fits(words.prefix(split).joined(separator:" ")) && fits(words.dropFirst(split).joined(separator:" ")) { return name }
        }
    }
    if let last = words.last(where:fits) { return last.prefix(1).uppercased() + last.dropFirst() }
    return "Meal"
}

struct MealTile: View {
    let c: TileContext
    @ObservedObject private var kitchen = Kitchen.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let phase: Phase = c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : kitchen.phase
            let sample = Dish(name:c.previewExample == "Long name" ? "Roasted sweet potato tacos" : "Ramen",drawing:c.previewExample == "Long name" ? .taco : .noodles)
            let dinner = c.isPreview ? (c.previewState == .empty ? nil : sample) : kitchen.plan.dinner(tick.date)
            MealFace(size:c.size, dish:dinner, phase:phase, isHovered:c.isHovered,
                     isPressed:c.isPressed, isPopupOpen:c.isPopupOpen)
        }
    }
}

struct MealFace: View {
    let size: CGSize
    let dish: Dish?
    let phase: Phase
    var isHovered = false
    var isPressed = false
    var isPopupOpen = false
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let h = size.height, w = size.width
        let wide = w > h * 1.95
        let small = h < 38
        let tiny = !wide && w < 43
        let label = phase == .loading ? (w < 60 ? "Wait" : "Loading") : phase == .failed ? "Retry" : dish?.name ?? "Plan"
        let drawing: Drawing = phase == .loading ? .egg : phase == .failed ? .tomato : dish?.drawing ?? .tomato
        let large = wide && h >= 46
        let inset: CGFloat = 1
        let pad = wide ? max(3,h*0.09) : max(2,h*0.055)
        let handle = max(4,h*0.094)
        let drawingSize = h*0.59
        let gap = h*0.09
        let artPadding = h*0.11
        // Text rounds fractional proposals up. Reserve whole points inside the magnet.
        let innerWidth = w - 2*(inset + pad)
        let besideArt = floor(innerWidth - handle - pad - drawingSize - gap - 2*artPadding)
        let withArt = wide && w >= 94 && (large || tileName(label,width:besideArt,twoLines:false) == label)
        let textPadding: CGFloat = withArt ? artPadding : w > 60 ? 5 : 2
        let available = max(0,withArt ? besideArt : floor(innerWidth - 2*textPadding))
        let fullTitle = large && dish == nil && phase == .ready ? "Plan dinner" : label
        let title = tileName(fullTitle, width:available, twoLines:!small && (!wide || large))
        let artOnly = tiny || (!wide && title == "Meal" && label != title)
        let roomForLabel = (large && (dish != nil || phase != .ready)) || (!wide && h >= 55 && w >= 66)
        let showDinner = roomForLabel && title.count <= 10 && title != "Dinner"
            && tileName(title,width:available,twoLines:false) == title
        let radius = min(w,h)*0.23
        let fontSize = wide ? max(13,min(h*0.36, max(18, w*0.104))) : min(20,max(13,w * 0.22))
        let accent = isPopupOpen ? Color.ocean : Color.pop
        let focused = isHovered || isPopupOpen
        return ZStack {
            Enamel(radius:radius)
            HStack(spacing:wide ? pad : 0) {
                if withArt { Chrome().frame(width:handle).padding(.vertical,h*0.08) }
                HStack(spacing:withArt ? gap : 0) {
                    if withArt || artOnly {
                        let side = artOnly ? h*0.64 : drawingSize
                        Group {
                            if artOnly && phase != .ready {
                                Image(systemName: phase == .loading ? "hourglass" : "arrow.clockwise")
                                    .font(.round(max(11,h*0.5),.bold))
                            } else { FoodArt(drawing:drawing) }
                        }
                            .frame(width:side, height:side)
                            .rotationEffect(.degrees(isHovered && !reduce ? -10 : 0))
                    }
                    if !artOnly {
                        VStack(alignment:wide ? .leading : .center,spacing:0) {
                            if showDinner {
                                HStack(spacing:3) {
                                    if !wide {
                                        FoodArt(drawing:drawing).frame(width:h*0.31,height:h*0.31)
                                    }
                                    Text("Dinner").font(.round(max(10,min(12,h*0.18)),.bold))
                                }
                            }
                            Text(title).font(.round(fontSize,.heavy))
                                .lineLimit(small || (wide && !large) || showDinner ? 1 : 2)
                                .multilineTextAlignment(wide ? .leading : .center)
                                .minimumScaleFactor(min(1,10/fontSize))
                        }.frame(width:available, alignment:withArt ? .leading : .center)
                    }
                }
                .foregroundStyle(Color.ink)
                .padding(.horizontal,artOnly ? 0 : textPadding)
                .padding(.bottom,h*0.045)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Rubber(color:drawing.tint,radius:radius*0.72,depth:max(1,h*0.045)))
                .offset(y:isPressed ? 1 : isHovered && !reduce ? -1 : 0)
            }.padding(pad)
            RoundedRectangle(cornerRadius:radius,style:.continuous)
                .strokeBorder(accent.opacity(focused ? 1 : 0),lineWidth:isPopupOpen ? 2.5 : 1.5)
        }
        .padding(inset)
        .scaleEffect(isPressed ? 0.93 : 1)
        .animation(reduce ? nil : .spring(response:0.31,dampingFraction:0.72),value:isHovered)
        .animation(reduce ? nil : .easeOut(duration:0.11),value:isPressed)
        .tileValue("Dinner, " + label)
    }
}

struct Fridge: View {
    let c: PopupContext
    @ObservedObject private var kitchen = Kitchen.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let phase: Phase = c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : kitchen.phase
            let date = c.isPreview ? fixtureDate() : tick.date
            ZStack {
                Enamel(radius:20)
                Chrome().frame(width:15,height:192).frame(maxWidth:.infinity,alignment:.leading).padding(.leading,12)
                if phase == .ready {
                    Board(plan:c.isPreview ? .constant(sample(date)) : $kitchen.plan, date:date,preview:c.isPreview)
                        .padding(.leading,38).padding(.trailing,18).padding(.vertical,16)
                        .id(Dates(date).key)
                } else {
                    VStack(spacing:12) {
                        FoodArt(drawing:.tomato).frame(width:70,height:70)
                        Text("Meal Magnets").font(.round(28,.heavy))
                        Text(phase == .failed ? "Couldn’t open your saved meals." : "Loading your meals…")
                            .font(.round(15)).foregroundStyle(Color.muted)
                        if phase == .failed {
                            Button { Task { await kitchen.load() } } label: {
                                Text("Try again").foregroundStyle(.white).padding(.horizontal,16).padding(.vertical,8)
                                    .background(Color.ocean,in:Capsule())
                            }
                        }
                    }
                }
                if !c.isPreview && kitchen.saveFailed {
                    Button("Changes aren’t saved. Click to retry.") { kitchen.save() }
                        .padding(8).background(.white,in:Capsule()).frame(maxHeight:.infinity,alignment:.bottom).padding(8)
                }
            }
        }
        .foregroundStyle(Color.ink)
        .environment(\.colorScheme,.light)
        .font(.round(14))
        .buttonStyle(.plain)
    }

    func sample(_ date: Date) -> Planner {
        if c.previewState == .empty { return Planner() }
        var plan = Planner.sample(Dates(date))
        if c.previewExample == "New dish" { plan.draft = Dish(name:"Caprese",ingredients:"Tomatoes, basil, mozzarella") }
        if c.previewExample == "Long name" { plan.dishes[1] = Dish(id:plan.dishes[1].id,name:"Roasted sweet potato tacos",ingredients:"Sweet potatoes, Tortillas, Lime",drawing:.taco) }
        return plan
    }
}
