import DockMagicKit
import SwiftUI

struct RealHourglassPopup: View {
    let c: PopupContext
    let state: HourglassState
    let now: Date
    @ObservedObject private var model = HourglassModel.shared
    @Environment(\.accessibilityReduceMotion) private var reduced
    private var ended: Bool { state.left(now) == 0 }
    private var active: Bool { state.phase == .running && !ended }
    private var paused: Bool { state.phase == .paused }
    private var action: String {
        active ? "Pause" : paused ? "Resume" : ended ? "Flip again" : "Flip to start"
    }

    private func turn(reverse: Bool = false) {
        model.turn(reverse:reverse)
    }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Text("Real Hourglass").font(.system(size:23,weight:.medium,design:.serif))
                Spacer()
                Button { model.update { $0.reset() } } label: {
                    Image(systemName:"arrow.counterclockwise").frame(width:29,height:29)
                }.help("Reset timer").accessibilityLabel("Reset timer")
                Button { model.update { $0.alerts.toggle() } } label: {
                    Image(systemName:state.alerts && !model.alertError ? "bell" : "bell.slash")
                        .frame(width:29,height:29)
                }.help(state.alerts ? "Turn off notifications" : "Turn on notifications")
                 .accessibilityLabel(state.alerts ? "Turn off notifications" : "Turn on notifications")
            }.font(.system(size:16,weight:.medium)).frame(height:32)
            instrument.padding(.top,6)
            message.frame(height:20)
            Divider().overlay(Color.walnut.opacity(0.2)).padding(.top,9)
            palette.frame(height:58)
            actions.frame(height:43)
        }
        .lineLimit(1)
        .padding(.horizontal,18)
        .padding(.vertical,14)
        .frame(width:c.size.width,height:c.size.height)
        .background { Limestone() }
        .buttonStyle(.plain)
        .disabled(!c.isPreview && !model.loaded && !model.loadError)
        .foregroundStyle(Color.umber)
    }

    private var instrument: some View {
        let flow = Flow(fraction:state.upper(now),sand:state.sand,deadline:state.deadline)
        return ZStack(alignment:.top) {
            MinuteRing(minutes:state.minutes,editable:state.adjustable) { value in
                model.update { $0.select(value) }
            }
            Ellipse().fill(Color(0x603911).opacity(0.34))
                .frame(width:116,height:10).blur(radius:4).offset(y:216)
                .allowsHitTesting(false)
            movingGlass(flow)
                .frame(width:98,height:154)
                .shadow(color:Color(0x422600).opacity(0.20),radius:5,x:4,y:5)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onEnded { value in
                    let swipe = hypot(value.translation.width,value.translation.height) > 30
                    turn(reverse:swipe && (active || paused))
                })
                .accessibilityElement(children:.ignore).accessibilityLabel(action)
                .accessibilityAddTraits(.isButton).accessibilityAction { turn() }
                .help(active || paused ? "Tap to \(action.lowercased()) or swipe to reverse" : "Flip to start")
                .offset(y:68)
            VStack(spacing:0) {
                Spacer(minLength:0)
                Text(state.readout(now)).font(.system(size:44,weight:.medium,design:.serif))
                    .monospacedDigit()
                    .frame(width:176,height:58)
            }.allowsHitTesting(false)
        }.frame(width:330,height:289)
    }

    @ViewBuilder private func movingGlass(_ flow: Flow) -> some View {
        if !c.isPreview, !reduced, let start = model.turnStarted, now.timeIntervalSince(start) < 0.65 {
            DMAnimation(c, fps: 30) { _ in
                let date = Date.now
                let t = max(0, min(1, date.timeIntervalSince(start) / 0.65))
                let progress = t*t*(3-2*t)
                Glass(flow:flow)
                    .overlay {
                        if progress > 0.85 { FallingGrains(flow:flow,date:date) }
                    }
                    .rotationEffect(.degrees(180*(progress-1)))
            }
        } else {
            Glass(flow:flow)
                .overlay {
                    if state.phase == .running {
                        DMAnimation(c, fps: 22) { _ in
                            FallingGrains(flow:flow,date:c.isPreview ? now : .now)
                        }
                    }
                }
        }
    }

    @ViewBuilder private var message: some View {
        if model.loadError && !c.isPreview {
            Button("Couldn’t load timer · Retry") { Task { await model.load() } }
        } else {
            let status = ended ? "Time’s up" : active ? "Remaining" : paused ? "Paused" : "Drag ring to set minutes"
            let detail = model.saveError ? " · Not saved" : model.alertError && state.alerts ? " · Alerts off" : ""
            Text(status.uppercased() + detail)
                .minimumScaleFactor(0.9)
                .font(.system(size:11,weight:.semibold)).tracking(1.35).foregroundStyle(Color.walnut)
        }
    }

    private var palette: some View {
        HStack(spacing:11) {
            Text("Sand").font(.system(size:15,weight:.semibold))
            Spacer()
            ForEach(Sand.allCases,id:\.self) { sand in
                let selected = state.sand == sand
                Button { model.update { $0.sand = sand } } label: {
                    Circle().fill(RadialGradient(colors:sand.tones,center:.topLeading,startRadius:0,endRadius:35))
                        .overlay(MaterialArt.noise.resizable().blendMode(.overlay).opacity(0.65).clipShape(Circle()))
                        .overlay(Circle().strokeBorder(Color.umber.opacity(0.2)))
                        .frame(width:24,height:24)
                        .overlay {
                            if selected {
                                Image(systemName:"checkmark").font(.system(size:12,weight:.bold)).foregroundStyle(.white).shadow(radius:1)
                            }
                        }.frame(width:32,height:32)
                        .overlay(Circle().strokeBorder(selected ? Color.umber : .clear,lineWidth:1.6))
                        .contentShape(Circle())
                }
                .help(sand.rawValue).accessibilityLabel(sand.rawValue)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }

    private var actions: some View {
        HStack(spacing:10) {
            Button { turn() } label: {
                Label(action,systemImage:active ? "pause.fill" : paused ? "play.fill" : "arrow.triangle.2.circlepath")
                    .frame(maxWidth:.infinity,maxHeight:.infinity)
                    .foregroundStyle(Color(0xfff8e8))
                    .background(LinearGradient(colors:[Color(0x57402c),Color(0x392919)],startPoint:.top,endPoint:.bottom),in:Capsule())
                    .contentShape(Capsule())
            }.keyboardShortcut(.space,modifiers:[])
            if active || paused {
                Button { turn(reverse:true) } label: {
                    Label("Reverse",systemImage:"arrow.triangle.2.circlepath")
                        .frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(.white.opacity(0.32),in:Capsule())
                        .overlay(Capsule().strokeBorder(Color.walnut.opacity(0.56)))
                        .contentShape(Capsule())
                }.keyboardShortcut("r",modifiers:[])
            }
        }.font(.system(size:15,weight:.semibold))
    }
}
