import DockMagicKit
import SwiftUI

struct RaceSplits: DockWidget {
    let id = "race-splits"
    let name = "Race Splits"
    let symbol = "figure.run"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 650, height: 556)
        return PopupSizing(preferred: size, min: size, max: size)
    }
    var previewStates: [PreviewState] { [.empty, .loading, .failed] }
    var previewExamples: [String] { ["Miles", "Even", "Race day", "Custom", "Unrolling", "Invalid distance"] }
    func tile(_ c: TileContext) -> some View { RaceSplitsTile(c: c) }
    func popup(_ c: PopupContext) -> some View { RaceSplitsPopup(c: c) }
}

extension RaceStore {
    func display(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> (Plan, Phase) {
        guard preview else { return (plan, phase) }
        switch state {
        case .loading: return (Plan(), .loading)
        case .failed: return (Plan(), .failed)
        case .empty: return (Plan(), .ready)
        default: return (.example(example, now: now), .ready)
        }
    }
}

struct RaceSplitsTile: View {
    let c: TileContext
    @ObservedObject private var store = RaceStore.shared
    var sampleRoll: CGFloat? { c.isPreview && c.previewExample == "Unrolling" ? 0.52 : nil }
    var body: some View {
        let (plan, phase) = store.display(c.isPreview, c.previewState, c.previewExample)
        let days = plan.day?.days(from: store.now)
        let finished = (days ?? 0) < 0
        let band = finished ? nil : plan.band
        let message = phase == .failed ? "Read error" : phase == .loading ? "Loading" :
            finished ? "Race over" : plan.km == nil ? "Set distance" : "Set goal"
        let alert = !c.isPreview && store.saveError
        let race = plan.event == .custom ? (band.map { Band.number($0.distance) + " km" } ?? "Race") : plan.event.rawValue
        let shortRace = race.count > 7 && c.size.width < 60 ? "Custom" : race
        let label = alert ? "Unsaved" : band == nil ? "Race Splits" : plan.event == .custom ? race : plan.event.title
        let date = days.map { $0 == 0 ? "Today" : $0 == 1 ? "1 day" : "\($0) days" } ?? "Set date"
        let inset: CGFloat = c.size.height < 27 ? 0 : c.size.height < 35 ? 2 : 4
        let h = c.size.height - inset
        let w = c.size.width - inset
        let wide = w > 1.7*h
        let small = h < 50
        let urgent = days == 0 || days == 1 || alert
        let shape = RoundedRectangle(cornerRadius: min(6,h*0.095))
        ZStack {
            if wide {
                let strip = w * (small ? 0.40 : 0.30)
                HStack(spacing: 0) {
                    VStack(spacing: 0) {
                        BibTop(title: band != nil && w < 155 && !alert ? (race.count > 8 ? race : race + " goal") : label, urgent: urgent).frame(height: max(11,h*0.275))
                        if let band {
                            HStack(spacing: 3) {
                                if w >= 155 { Text("GOAL").font(.stamp(max(10,h*0.17))) }
                                Text(Band.clock(band.total)).font(.bib(max(14,h*0.45)))
                            }.frame(maxHeight: .infinity)
                            if !small {
                                Text("\(band.kilometrePace) /km").font(.stamp(h*0.234)).padding(.bottom,2)
                            }
                        } else {
                            Text(message).font(.bib(max(12,h*0.275))).frame(maxHeight: .infinity)
                        }
                    }.frame(width: w-strip).background(Stock())
                    ribbon(plan, band, days, date, height: h, urgent: urgent)
                        .frame(width: strip)
                }
            } else {
                stacked(plan, band, days:date, title:alert ? "Unsaved" :
                        band == nil ? (w > 57 ? "Race Splits" : "Race") : shortRace,
                        message:message, height:h, urgent:urgent)
            }
        }.lineLimit(1).minimumScaleFactor(0.64)
            .foregroundStyle(Color.ink)
            .frame(width: w,height: h)
            .background(Stock())
            .clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? Color.ink : .white.opacity(c.isHovered ? 0.97 : 0.42),
                                        lineWidth: h < 30 ? 0.4 : c.isHovered || c.isPopupOpen ? 1.7 : 0.6))
            .brightness(c.isPressed ? -0.14 : c.isHovered ? 0.055 : 0)
            .scaleEffect(c.isPressed ? 0.96 : 1)
            .frame(width: c.size.width,height: c.size.height)
            .tileValue(band.map { "\(label) goal \(Band.clock($0.total)), \($0.kilometrePace) per kilometre, \(date)" } ?? message)
    }

    private func stacked(_ plan: Plan, _ band: Band?, days: String, title: String,
                         message: String, height h: CGFloat, urgent: Bool) -> some View {
        let tiny = h < 26
        let compact = h < 35
        let lip = tiny ? 1 : compact ? 1.6 : max(2.3,h*0.07)
        let top = tiny ? 6.5 : compact ? 8.0 : max(10,h*0.25)
        let foot = tiny ? 7 : compact ? 8.7 : max(11,h*0.245)
        let needsTwoLines = (band?.kilometrePace.count ?? 0) > 5 || days.count > 7
        let longPace = h >= 54 && band != nil && needsTwoLines
        let line = h * 0.19
        let folds = FoldSequence.tile(longPace ? [top,h-top-2*line-lip,line,line] : [top,h-top-foot-lip,foot])
        let heading = band != nil && !compact && title.count <= 7 && title != "Unsaved" ? title + " goal" : title
        return Unrolling(key:band == nil ? nil : plan.movement, sequence:folds, preview:sampleRoll) { progress in
            FoldingPaper(sequence:folds,progress:progress,lip:lip) { i in
                Group {
                    if i == 0 {
                        if compact {
                            HStack(spacing:1) {
                                let showChecks = heading.count <= 4
                                if showChecks { Checks(rows:2).frame(width:tiny ? 5 : 7,height:4) }
                                Text(heading.uppercased()).font(.bib(tiny ? 8 : 9.5)).italic()
                                    .fixedSize(horizontal:false,vertical:true)
                                    .frame(maxWidth:.infinity)
                                if showChecks { Checks(rows:2).frame(width:tiny ? 5 : 7,height:4) }
                            }
                            .foregroundStyle(.white).padding(.horizontal,2)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(urgent ? Color.brick : Color.vermilion)
                        } else {
                            BibTop(title:heading, urgent:urgent)
                        }
                    } else if i == 1 {
                        Text(band.map { Band.clock($0.total) } ?? message)
                            .font(.bib(tiny ? 10.8 : compact ? 13.4 : max(14,h*(band == nil || longPace ? 0.28 : 0.37))))
                            .fixedSize(horizontal:false, vertical:true)
                            .offset(y:compact ? 0.45 : 0)
                            .padding(.horizontal,1)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(Stock().overlay(Color.gold.opacity(0.12)))
                    } else {
                        HStack(spacing:2) {
                            if let band {
                                if longPace {
                                    Text(i == 2 ? band.kilometrePace + "/km" : days)
                                        .font(.bib(line*0.85))
                                } else if h >= 46 && !needsTwoLines {
                                    Text(verbatim:band.kilometrePace + "/km  ·  " + days)
                                } else {
                                    Text(compact ? days.uppercased() : days)
                                }
                            } else {
                                Checks(rows:2).frame(width:h*0.29,height:foot*0.60)
                                Image(systemName:"figure.run")
                                    .font(.system(size:foot*0.82,weight:.bold))
                                Checks(rows:2).frame(width:h*0.29,height:foot*0.60)
                            }
                        }
                        .font(.bib(tiny ? 8 : compact ? 9.5 : max(10,h*0.19)))
                        .fixedSize(horizontal:false,vertical:true)
                        .offset(y:compact ? 0.4 : 0)
                        .padding(.horizontal,1)
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(Stock(yellow:true))
                    }
                }
                .overlay(alignment:.bottom) {
                    if i < folds.heights.count-1 {
                        if h < 45 || (longPace && i == 2) {
                            HStack(spacing:0) {
                                Perforation(small:true).frame(width:compact ? 4 : 8)
                                Spacer()
                                Perforation(small:true).frame(width:compact ? 4 : 8)
                            }.offset(y:compact && i == 1 ? 1.5 : 0)
                        } else { Perforation(small:true) }
                    }
                }
            } open: { EmptyView() }
        }
    }

    private func ribbon(_ plan: Plan, _ band: Band?, _ days: Int?, _ date: String, height h: CGFloat, urgent: Bool) -> some View {
        let lip = max(3,h*0.10)
        let length = h-lip
        let small = h < 50
        let printPace = small && (band?.kilometrePace.count ?? 6) <= 5 && (days ?? 0) <= 999
        let splitDays = !printPace && (days ?? 0) > 0
        let folds = FoldSequence.tile(printPace
            ? [length*0.19,length*0.42,length*0.39]
            : [length*0.24,length*0.46,length*0.30])
        return Unrolling(key:band == nil ? nil : plan.movement,sequence:folds,preview:sampleRoll) { progress in
            FoldingPaper(sequence:folds,progress:progress,lip:lip) { i in
                Group {
                    if i == 0 {
                        Checks(rows:2).frame(height:h*(printPace ? 0.10 : 0.125)).padding(.horizontal,3)
                    } else if i == 1 {
                        if band == nil {
                            Image(systemName:"figure.run").font(.system(size:h*0.32,weight:.heavy))
                        } else if let days, splitDays {
                            Text("\(days)").font(.bib(h*0.39))
                        } else if !printPace && days == nil {
                            Text("Race day").font(.bib(max(10,h*0.22)))
                        } else {
                            Text(date).font(.bib(max(10.5,h*0.28)))
                        }
                    } else if let band, printPace {
                        Text(band.kilometrePace + "/km").font(.bib(max(10,h*0.265)))
                    } else if band != nil, let days, splitDays {
                        Text(small ? "DAYS" : days == 1 ? "day left" : "days left")
                            .font(.stamp(max(9,h*0.18)))
                    } else if band != nil {
                        Text(days == nil ? "Set date" : "Race day").font(.stamp(max(10,h*0.17)))
                    } else {
                        HStack(spacing:h*0.055) {
                            ForEach(0..<4,id:\.self) { _ in
                                Capsule().fill(Color.ink.opacity(0.77))
                                    .frame(width:h*0.10,height:h*0.055)
                                    .shadow(color:.white.opacity(0.9),radius:0,y:0.7)
                            }
                        }
                    }
                }
                .fixedSize(horizontal:false,vertical:true)
                .foregroundStyle(urgent ? Color.brick : Color.ink)
                .padding(.horizontal,printPace ? 1 : 2)
                .padding(.bottom,i < 2 ? 1.4 : 0)
                .frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Stock(yellow:true))
                .overlay(alignment:.bottom) {
                    if i < 2 { Perforation(small:true) }
                }
            } open: { EmptyView() }
        }
        .overlay(alignment:.leading) { Rectangle().fill(.black.opacity(0.18)).frame(width:1) }
    }
}
