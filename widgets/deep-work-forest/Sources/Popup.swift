import SwiftUI
import DockMagicKit

struct GardenPopup: View {
    let c: PopupContext
    let g: Garden
    let now: Date
    @ObservedObject private var model = Conservatory.shared
    @State private var confirming = false
    var night: Bool { g.phase == .resting }
    var fg: Color { night ? cream : textInk }

    var body: some View {
        VStack(spacing:0) {
            VStack(spacing:0) {
                masthead
                HStack(spacing:0) {
                    Jar(species:g.plant,stage:g.stage(now)).equatable()
                        .frame(width:194,height:182)
                        .overlay {
                            if g.phase.timed {
                                DMAnimation(c,fps:8) { t in Lights(time:t,night:night) }
                            }
                        }
                    controls.frame(width:182)
                }.padding(.trailing,10).frame(height:186)
            }
            .frame(width:432,height:240,alignment:.top)
            .background(Landscape(night:night).equatable())
            .foregroundStyle(fg)
            HStack(spacing:8) {
                if g.phase == .ready { speciesPicker }
                else { sessionBar }
            }
            .frame(width:392,height:62)
            .overlay(alignment:.bottom) { Rectangle().fill(quiet.opacity(0.2)).frame(height:1) }
            Shelf(jars:g.jars(now)).equatable().frame(width:392,height:154)
        }
        .foregroundStyle(textInk)
        .frame(width:432,height:456)
        .background(cream)
        .font(.system(size:13,weight:.medium))
        .buttonStyle(.plain)
        .disabled(!c.isPreview && !model.loaded && !model.storageIssue)
        .onChange(of:g.phase) { _,_ in confirming = false }
    }

    var masthead: some View {
        HStack(spacing:7) {
            Text("Focus Terrarium").font(.system(size:22,weight:.semibold,design:.serif))
            Spacer(minLength:0)
            if !c.isPreview && model.storageIssue {
                Button(model.loaded ? "Save failed · Retry" : "Load failed · Retry") {
                    Task { await model.retry() }
                }.font(.system(size:11))
            } else if !g.alerts || (!c.isPreview && model.alertIssue) {
                Text("Alerts off").font(.system(size:12))
            }
            Button { model.send(.alerts) } label: {
                Image(systemName: g.alerts && !model.alertIssue ? "bell" : "bell.slash")
                    .font(.system(size:15,weight:.medium)).frame(width:31,height:31)
                    .background(fg.opacity(0.075),in:Circle())
            }
            .help(model.alertIssue ? "Notifications unavailable. Check notification permissions." :
                  g.alerts ? "Turn off focus and break alerts" : "Turn on focus and break alerts")
            .accessibilityLabel(g.alerts ? "Turn off alerts" : "Turn on alerts")
            .disabled(!c.isPreview && !model.loaded)
        }.padding(.horizontal,20).padding(.top,6).frame(height:48)
    }

    var heading: String {
        switch g.phase {
        case .ready: return "Focus time"
        case .growing: return "Focusing"
        case .paused: return "Paused"
        case .grown: return "Fully grown"
        case .resting: return "Firefly break"
        }
    }

    var controls: some View {
        VStack(spacing:0) {
            Text(heading.uppercased()).tracking(1.8)
                .font(.system(size:11, weight:.bold)).foregroundStyle(night ? cream : pine)
            if g.phase == .grown {
                Text("Well done!").font(.system(size:31,weight:.medium,design:.serif)).frame(height:64)
            } else {
                Text(g.clock(now))
                    .font(.system(size:50,weight:.medium,design:.serif)).monospacedDigit()
                    .frame(height:64)
            }
            Group {
                if g.phase == .ready {
                    HStack(spacing:2) {
                        ForEach([25,50],id:\.self) { m in
                            Button { model.send(.length(m)) } label: {
                                Text("\(m) min").font(.system(size:13,weight:.semibold))
                                    .frame(width:85,height:27)
                                    .background(g.minutes == m ? Color.white : .clear,in:Capsule())
                                    .contentShape(Capsule())
                            }.accessibilityAddTraits(g.minutes == m ? .isSelected : [])
                        }
                    }.padding(3).background(pine.opacity(0.11),in:Capsule())
                } else if g.phase == .grown {
                    Text("Take a firefly break?").foregroundStyle(quiet)
                } else {
                    ProgressStem(fraction:g.progress(now),night:night).frame(width:168,height:5)
                }
            }.frame(height:33)
            Spacer().frame(height:12)
            switch g.phase {
            case .ready: action("Start focus","play.fill",.start)
            case .growing: action("Pause","pause.fill",.pause)
            case .paused: action("Resume","play.fill",.resume)
            case .grown: action("5 min break","sparkles",.rest)
            case .resting: action("End break","sunrise.fill",.skip)
            }
        }
    }

    func action(_ title: String,_ symbol: String,_ command: Action) -> some View {
        Button { model.send(command) } label: {
            HStack(spacing:8) {
                Image(systemName:symbol).font(.system(size:12))
                Text(title).font(.system(size:14,weight:.semibold))
            }.foregroundStyle(night ? textInk : cream)
                .frame(width:178,height:38)
                .background(night ? ink(0xffe7a4) : pine,in:Capsule())
                .contentShape(Capsule())
        }.keyboardShortcut(.defaultAction)
    }

    var speciesPicker: some View {
        ForEach(Species.allCases,id:\.self) { plant in
            let chosen = plant == g.plant
            Button { model.send(.choose(plant)) } label: {
                HStack(spacing:4) {
                    Cutting(plant:plant)
                    Text(plant.rawValue).font(.system(size:13,weight:.semibold))
                    if chosen {
                        Image(systemName:"checkmark").font(.system(size:10,weight:.bold))
                    }
                }
                .frame(maxWidth:.infinity).frame(height:40)
                .background(chosen ? ink(0xe2edd8) : Color.white.opacity(0.38),in:RoundedRectangle(cornerRadius:12))
                .overlay { RoundedRectangle(cornerRadius:12).strokeBorder(pine.opacity(chosen ? 0.74 : 0.16)) }
                .contentShape(Rectangle())
            }.accessibilityAddTraits(chosen ? .isSelected : [])
        }
    }

    @ViewBuilder var sessionBar: some View {
        if confirming && g.phase.focusing {
            Text("Keep only a sprout?")
            Spacer()
            Button("Cancel") { confirming = false }.frame(height:32)
            Button { model.send(.abandon) } label: {
                Text("Give up").padding(.horizontal,14).frame(height:32)
                    .foregroundStyle(.white).background(ink(0x934c36),in:Capsule())
            }
        } else {
            Cutting(plant:g.plant)
            Text(g.plant.rawValue).font(.system(size:15,weight:.semibold,design:.serif))
            Text("·").foregroundStyle(quiet)
            Text(g.phase.focusing ? "\(g.minutes) min session" : "\(g.minutes) min complete")
                .foregroundStyle(quiet)
            Spacer()
            if g.phase.focusing {
                Button { confirming = true } label: {
                    Text("Give up").foregroundStyle(ink(0x8c4434)).frame(width:82,height:32)
                        .background(ink(0x994427,0.075),in:Capsule())
                }
            } else if g.phase == .grown {
                Button("Skip break") { model.send(.skip) }.frame(height:32)
            } else {
                Image(systemName:"sparkles").foregroundStyle(ink(0xb17619))
            }
        }
    }
}

struct Shelf: View, Equatable {
    let jars: [Specimen]
    @State private var page = 0
    static func ==(lhs: Shelf, rhs: Shelf) -> Bool { lhs.jars == rhs.jars }
    private var last: Int { max(0,(jars.count-1)/5) }
    private var current: Int { min(last,page) }
    private var total: String { Garden.time(jars.reduce(0) { $0+$1.seconds }) }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:8) {
                Text("This week").font(.system(size:18,weight:.semibold,design:.serif))
                Spacer(minLength:0)
                Text("\(jars.count) \(jars.count == 1 ? "jar" : "jars")  ·  \(total)")
                    .font(.system(size:13,weight:.semibold)).foregroundStyle(quiet)
                if last > 0 {
                    HStack(spacing:3) {
                        arrow(-1)
                        Text("\(current+1)/\(last+1)").font(.system(size:11,weight:.medium)).monospacedDigit()
                        arrow(1)
                    }
                }
            }.frame(height:42)
            if jars.isEmpty {
                VStack(spacing:4) {
                    Image(systemName:"leaf").font(.system(size:19))
                    Text("Your first jar will go here.").font(.system(size:15,design:.serif))
                    Text("A full session grows a plant. Stop early to keep a sprout.")
                        .font(.system(size:12))
                }.foregroundStyle(quiet).frame(height:82)
                Plank()
                Spacer(minLength:0)
            } else {
                HStack(spacing:0) {
                    ForEach(0..<5,id:\.self) { slot in
                        let i = current*5+slot
                        VStack(spacing:0) {
                            if jars.indices.contains(i) {
                                let jar = jars[i]
                                Jar(species:jar.plant,stage:jar.mature ? 10 : 0)
                                    .frame(width:65,height:72)
                                Spacer().frame(height:12)
                                Text("\(day(jar.ended)) · \(Garden.time(jar.seconds))")
                                    .font(.system(size:11,weight:.medium)).foregroundStyle(quiet)
                            }
                        }.frame(maxWidth:.infinity)
                            .help(jars.indices.contains(i) ? details(jars[i]) : "")
                    }
                }
                .background(alignment:.top) { Plank().padding(.top,69) }
                Spacer(minLength:0)
            }
        }.onChange(of:jars.count) { _,_ in page = 0 }
    }

    func day(_ date: Date) -> String {
        ["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][Calendar.current.component(.weekday,from:date)-1]
    }

    func details(_ jar: Specimen) -> String {
        "\(jar.plant.rawValue) \(jar.mature ? "plant" : "sprout") · \(day(jar.ended)) · \(Int(jar.seconds)/60) min \(Int(jar.seconds)%60) sec"
    }

    func arrow(_ direction: Int) -> some View {
        Button { page = current+direction } label: {
            Image(systemName:direction < 0 ? "chevron.left" : "chevron.right")
                .font(.system(size:11,weight:.bold)).frame(width:23,height:23)
                .background(pine.opacity(0.08),in:Circle())
        }
        .disabled(!(0...last).contains(current+direction))
        .accessibilityLabel(direction < 0 ? "Newer jars" : "Older jars")
    }
}
