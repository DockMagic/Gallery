import SwiftUI
import DockMagicKit

struct LiftPopup: View {
    let c: PopupContext
    @ObservedObject private var desk = Desk.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var confirming = false
    private let names = ["Ada","Leo","Iris","Max","Eve","Otis"]

    func act(_ action: Desk.Action) { desk.act(action,reduce:reduce) }

    var body: some View {
        let r = c.isPreview ? Round.preview(c.previewState,c.previewExample) : desk.round
        let hotel = r.hotel
        VStack(spacing:0) {
            VStack(spacing:1) {
                Text("Lift Rounds").font(.system(size:31,weight:.semibold,design:.serif))
                    .frame(maxWidth:.infinity).background { Wings() }
                Text(r.date.formatted(.dateTime.weekday(.wide).month(.wide).day().locale(Locale(identifier:"en_US"))).uppercased())
                    .font(.system(size:11,weight:.bold)).tracking(1.8).foregroundStyle(gold)
            }.frame(height:56)
            if let stop = r.stop {
                HStack(spacing:16) {
                    HStack(spacing:0) {
                        machinery(r,hotel).allowsHitTesting(!r.finished)
                        Landings(stop:stop,hotel:hotel,moving:r.transfer?.index)
                    }
                    VStack(spacing:8) {
                        scores(r,stop,hotel)
                        VStack(spacing:0) {
                            ForEach(hotel.guests.indices.reversed(),id:\.self) { i in
                                ticket(i,hotel,stop)
                            }
                        }
                        .background(ink.opacity(0.76))
                        .overlay { Rectangle().strokeBorder(gold.opacity(0.54),lineWidth:1) }
                    }
                }.frame(height:444)
                    .overlay {
                        if let move = r.transfer, !reduce {
                            DMAnimation(c, fps:30) { _ in
                                token(move, hotel.guests[move.index].bags)
                            }.allowsHitTesting(false)
                        }
                    }
                    .padding(.top,8)
                    .disabled(r.moving || r.mode != .ready || confirming)
                footer(r,stop,hotel).frame(height:52)
            } else {
                ArrivalHall(mode:r.mode) {
                    if r.mode == .failed { desk.sync(retry:true) } else { act(.start) }
                }.frame(maxHeight:.infinity)
            }
        }
        .frame(width:656,height:560)
        .frame(width:704,height:600)
        .foregroundStyle(cream)
        .background { Enamel() }
        .onAppear { if !c.isPreview { desk.sync() } }
        .onChange(of:r.date) { _,_ in confirming = false }
    }

    func token(_ move:Transfer,_ count:Int) -> some View {
        let t = move.fraction(ProcessInfo.processInfo.systemUptime - move.began)
        let origin = 136 + 56 * Double(move.row)
        let target = 136 + 56 * Double(6-move.floor)
        return VStack(spacing:-5) {
            Portrait(index:move.index)
            HStack(spacing:1) {
                ForEach(0..<count,id:\.self) { _ in Luggage(size:13) }
            }
        }
        .scaleEffect(1-0.49*t)
        .position(x:315-205*t,y:origin+(target-origin)*t)
    }

    func machinery(_ r:Round,_ hotel:Hotel) -> some View {
        let riders = r.riders
        let load = riders.reduce(0) { $0 + hotel.guests[$1].bags }
        return VStack(spacing:8) {
            if r.trip != nil && !reduce {
                DMAnimation(c, fps:30) { _ in lift(r.position,load,riders) }
            } else {
                lift(Position(floor:Double(r.stop?.floor ?? 1),closed:c.previewExample == "Closed doors" || r.showingResult ? 1:0),load,riders)
            }
        }.frame(width:164,height:444)
    }

    func lift(_ pose:Position,_ load:Int,_ riders:[Int]) -> some View {
        VStack(spacing:8) {
            Indicator(floor:pose.floor,glow:pose.glow).frame(width:164,height:100)
            HStack(spacing:10) {
                VStack(spacing:0) {
                    ForEach((1...6).reversed(),id:\.self) { f in
                        let here = Int(pose.floor.rounded()) == f
                        Button { act(.ride(f)) } label: { FloorKey(floor:f,here:here) }
                            .buttonStyle(.plain).frame(width:46,height:56)
                            .allowsHitTesting(!here)
                            .accessibilityLabel(here ? "At Floor \(f)" : "Go to Floor \(f)")
                    }
                }
                Shaft(pose:pose,bags:load,riders:riders).frame(width:108,height:336)
            }
        }
    }

    func scores(_ r:Round,_ stop:Stop,_ hotel:Hotel) -> some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                score("Floors travelled",String(stop.distance))
                joint
                score("Best possible",r.best.map(String.init) ?? "—")
                joint
                score("Suitcases","\(stop.load(hotel)) of 5")
            }.frame(height:74)
                .background(LinearGradient(colors:[ink.opacity(0.85),teal.opacity(0.7)],startPoint:.top,endPoint:.bottom))
                .overlay { Rectangle().strokeBorder(metal,lineWidth:1) }
            HStack(spacing:0) {
                marker("Guest",119)
                marker("Now",68)
                Spacer().frame(width:19)
                marker("To",66)
                marker("Action",92)
            }.frame(height:26).offset(y:5)
        }.frame(width:368,height:100)
    }

    var joint: some View { Rectangle().fill(gold.opacity(0.55)).frame(width:1,height:41) }
    func marker(_ label:String,_ w:Double) -> some View {
        Text(label.uppercased()).font(.system(size:10,weight:.bold)).tracking(1.3).foregroundStyle(gold).frame(width:w)
    }
    func score(_ title:String,_ value:String) -> some View {
        VStack(spacing:4) {
            Text(title).font(.system(size:13,weight:.medium)).foregroundStyle(gold)
            Text(value).font(.system(size:26,weight:.bold,design:.serif)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.42).allowsTightening(true)
        }.frame(maxWidth:.infinity)
    }

    func ticket(_ i:Int,_ hotel:Hotel,_ stop:Stop) -> some View {
        let guest = hotel.guests[i], place = stop.places[i]
        let riding = place == 0, here = place == stop.floor
        let arrived = place == guest.to
        let fits = guest.bags + stop.load(hotel) <= Hotel.capacity
        let position = riding ? "In lift" : "Floor \(place)"
        return HStack(spacing:0) {
            HStack(spacing:7) {
                Portrait(index:i)
                VStack(alignment:.leading,spacing:3) {
                    Text(names[i]).font(.system(size:16,weight:.semibold,design:.serif))
                    HStack(spacing:2) {
                        ForEach(0..<guest.bags,id:\.self) { _ in Luggage(size:15) }
                    }.accessibilityLabel("\(guest.bags) suitcases")
                }
            }.frame(width:119,alignment:.leading).offset(x:7)
            Text(position).fontWeight(.semibold).foregroundStyle(riding ? mint : cream).frame(width:68)
            Image(systemName:"arrow.right").font(.system(size:12,weight:.semibold)).foregroundStyle(gold).frame(width:19)
            Text("Floor \(guest.to)").fontWeight(.semibold).frame(width:66)
            Group {
                if arrived {
                    Label("Arrived",systemImage:"checkmark").foregroundStyle(mint)
                } else if riding || (here && fits) {
                    Button { act(.guest(i)) } label: {
                        Text(riding ? (stop.floor == guest.to ? "Deliver" : "Set down") : "Board")
                            .frame(width:76,height:31)
                    }.buttonStyle(KeyStyle(primary:!riding || stop.floor == guest.to))
                } else {
                    Text(here ? "Too heavy" : "Waiting").foregroundStyle(here ? Color(0xffb690) : cream.opacity(0.68))
                }
            }.font(.system(size:13,weight:.medium)).frame(width:92)
        }
        .font(.system(size:14)).frame(width:368,height:56)
        .background(riding ? teal : here && !arrived ? gold.opacity(0.13) : Color.clear)
        .overlay(alignment:.bottom) { Rectangle().fill(gold.opacity(0.29)).frame(height:1) }
    }

    func key(_ title:String, _ width:Double = 76, primary:Bool = false, _ action:@escaping ()->Void) -> some View {
        Button(action:action) { Text(title).frame(width:width,height:30) }.buttonStyle(KeyStyle(primary:primary))
    }

    @ViewBuilder func footer(_ r:Round,_ stop:Stop,_ hotel:Hotel) -> some View {
        HStack(spacing:10) {
            if r.mode == .unsaved {
                Text("This round hasn’t been saved. Retry before quitting.")
                Spacer()
                key("Retry",primary:true) { desk.sync(retry:true) }
            } else if confirming {
                Text("Restart today’s route and clear these moves?")
                Spacer()
                key("Cancel") { confirming = false }
                key("Restart",primary:true) { confirming = false; act(.start) }
            } else if r.showingResult {
                VStack(alignment:.leading,spacing:2) {
                    Text(r.summary)
                        .font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(mint)
                        .lineLimit(1).minimumScaleFactor(0.65)
                    if let earlier = r.shorterToday {
                        Text("Your best today was \(earlier) floors.").font(.system(size:13))
                    }
                }
                Spacer()
                key("Play again",105,primary:true) { act(.start) }
            } else {
                VStack(alignment:.leading,spacing:2) {
                    Text(r.trip.map { "Travelling to Floor \($0.to)" } ?? "Board or set down, then choose a floor.")
                        .fontWeight(.semibold)
                    Text("You can leave guests on any floor and return later.")
                        .foregroundStyle(cream.opacity(0.78)).font(.system(size:12))
                }
                Spacer()
                key("Undo",65) { act(.undo) }.disabled(r.record?.previous == nil)
                key("Restart") { confirming = true }
            }
        }.font(.system(size:14)).padding(.top,8).disabled(r.moving)
    }
}
