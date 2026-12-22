import SwiftUI
import DockMagicKit

struct Postmark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 0..<4 {
            for x in 0...67 {
                let a = CGFloat(x)
                let base = CGFloat(i * 4 + 4)
                let p = CGPoint(x:a,y:base+sin(a*0.14)*2.4)
                if x == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
        }
        return path
    }
}
struct Stamp: View {
    let card: Card
    var body: some View {
        VStack(spacing:3) {
            CityPrint(place:card.place,night:false,sky:.clear,miniature:true).frame(width:53,height:41)
            HStack {
                Text(card.place.country_code ?? "AIR").tracking(2)
                Spacer()
                Text("25").font(serif(12,true))
            }.font(.system(size:10,weight:.heavy)).foregroundStyle(Color.ivory)
        }
        .padding(4).frame(width:61).background(Color.rust).padding(4).background(Color.ivory)
        .overlay(Rectangle().strokeBorder(Color.paper,style:StrokeStyle(lineWidth:2.4,lineCap:.round,dash:[0.3,5])))
        .shadow(color:.black.opacity(0.16),radius:1,y:1)
        .rotationEffect(.degrees(7))
        .overlay(alignment:.bottomLeading) {
            Postmark().stroke(Color.navy.opacity(0.68),lineWidth:1).frame(width:72,height:24).rotationEffect(.degrees(-8)).offset(x:-34,y:1)
        }
    }
}

struct Front: View {
    let c: PopupContext
    let card: Card
    let now: Date
    let failed: Bool
    let multiple: Bool
    let deal: () -> Void
    let flip: () -> Void
    var body: some View {
        let night = card.night(now)
        let ink = night ? Color.ivory : .navy
        VStack(spacing:0) {
            Button(action:multiple ? deal : flip) {
                ZStack(alignment:.topLeading) {
                    CityPrint(place:card.place,night:night,sky:card.sky)
                    if card.sky.wet || card.sky == .snow {
                        DMAnimation(c,fps:10) { seconds in Flurry(sky:card.sky,seconds:seconds) }
                    }
                    VStack(alignment:.leading,spacing:1) {
                        Text((card.place.country ?? card.place.country_code ?? "").uppercased())
                            .tracking(2.1).font(.system(size:11,weight:.heavy)).minimumScaleFactor(0.8)
                        Text(card.place.name).font(serif(card.place.name.count > 15 ? 21 : card.place.name.count > 8 ? 30 : 43,true))
                            .lineLimit(2).minimumScaleFactor(0.43).multilineTextAlignment(.leading)
                            .frame(maxHeight:53,alignment:.topLeading)
                            .shadow(color:night ? .black.opacity(0.25) : .paper.opacity(0.68),radius:0,x:0.8,y:1.3)
                    }
                    .lineLimit(1).foregroundStyle(ink)
                    .frame(width:217,alignment:.leading)
                    .padding(.leading,17).padding(.top,15)
                }.frame(width:370,height:188).clipped().contentShape(Rectangle())
            }.accessibilityLabel(multiple ? "Deal next city" : "Show forecast")
            HStack(spacing:9) {
                Button(action:multiple ? deal : flip) {
                    HStack(spacing:9) {
                        if card.report != nil {
                            Image(systemName:card.sky.icon(night)).font(.system(size:20))
                                .foregroundStyle(Color.navy,Color.rust)
                            Text(card.degrees+"C").font(serif(23,true)).fixedSize()
                            Text(card.sky.rawValue).font(serif(14)).minimumScaleFactor(0.83)
                        } else {
                            Text(failed ? "Weather unavailable" : "Fetching weather…").font(serif(15))
                        }
                        Spacer(minLength:0)
                    }.contentShape(Rectangle())
                }
                Button(action:flip) {
                    Label("Forecast",systemImage:"arrow.triangle.2.circlepath")
                        .font(.system(size:12,weight:.bold)).foregroundStyle(Color.ivory)
                        .padding(.horizontal,11).frame(height:29).background(Color.rust,in:Capsule())
                }.keyboardShortcut("f",modifiers:[])
            }.padding(.horizontal,6).frame(height:43).padding(.top,3)
        }.foregroundStyle(Color.navy).padding(.top,2)
    }
}

struct Back: View {
    let card: Card
    let now: Date
    let failed: Bool
    let flip: () -> Void
    var body: some View {
        let days = card.forecast(now)
        VStack(spacing:7) {
            HStack {
                VStack(alignment:.leading,spacing:4) {
                    Text(card.place.name).font(serif(23,true)).minimumScaleFactor(0.5)
                    HStack(alignment:.firstTextBaseline,spacing:9) {
                        Text(card.place.clock(now)).font(serif(28,true)).monospacedDigit()
                        Text(card.place.format(now,"EEE, MMM d")).font(serif(14))
                    }
                    Text("LOCAL TIME").font(.system(size:10,weight:.bold)).tracking(1.8).foregroundStyle(Color.rust)
                }
                Spacer(minLength:10)
                Stamp(card:card).padding(.trailing,5)
            }.frame(height:78)
            Rectangle().fill(Color.rust.opacity(0.55)).frame(height:1)
            if !days.isEmpty {
                HStack(spacing:0) {
                    ForEach(days,id:\.date) { d in
                        let weather = Sky(d.code ?? -1)
                        VStack(spacing:4) {
                            Text(d.date == card.place.day(now) ? "Today" : d.weekday).font(serif(13,true))
                            Image(systemName:weather.icon()).font(.system(size:19))
                                .foregroundStyle(Color.navy,Color.rust).frame(height:24)
                                .help(weather.rawValue).accessibilityLabel(weather.rawValue)
                            Text(d.high.map { "\($0)°" } ?? "—").font(serif(16,true))
                            Text(d.low.map { "\($0)°" } ?? "—").font(serif(13))
                        }.frame(maxWidth:.infinity)
                    }
                }.frame(height:92)
            } else {
                Text(failed || card.report != nil ? "No recent forecast" : "Fetching forecast…")
                    .font(serif(16)).frame(height:92)
            }
            Rectangle().fill(Color.rust.opacity(0.55)).frame(height:1)
            HStack {
                Text("High and low · °C").font(serif(13))
                Spacer()
                Label("Back to skyline",systemImage:"arrow.triangle.2.circlepath")
                    .font(.system(size:12,weight:.bold)).foregroundStyle(Color.rust)
            }.frame(height:24)
        }.padding(.horizontal,10).foregroundStyle(Color.navy)
        .contentShape(Rectangle()).onTapGesture(perform:flip)
        .accessibilityAction(named:"Back to skyline",flip)
    }
}

struct TurningCard: View, Animatable {
    var angle: Double
    let c: PopupContext
    let card: Card
    let now: Date
    let failed: Bool
    let multiple: Bool
    let deal,flip: () -> Void
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    var body: some View {
        Group {
            if angle > 90 {
                Back(card:card,now:now,failed:failed,flip:flip)
            } else {
                Front(c:c,card:card,now:now,failed:failed,multiple:multiple,deal:deal,flip:flip)
            }
        }
        .frame(width:386,height:248).background(Color.paper)
        .overlay(Grain()).clipShape(RoundedRectangle(cornerRadius:5))
        .shadow(color:.black.opacity(0.32),radius:4,y:3)
        .rotation3DEffect(.degrees(angle > 90 ? angle-180 : angle),axis:(0,1,0),perspective:0.48)
    }
}
