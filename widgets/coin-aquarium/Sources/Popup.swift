import SwiftUI
import DockMagicKit

struct CoinAquariumPopup: View {
    let c: PopupContext
    @ObservedObject private var model = AquariumModel.shared
    @State private var selection = ""
    @State private var editing = false
    @State private var alert = false
    @State private var over = ""
    private var t: Tank { c.isPreview ? Tank.preview(c.previewState,example:c.previewExample) : model.tank }
    private var edit: Bool { editing || c.previewExample == "Edit fish" }
    private var selected: String { t.ids.contains(selection) ? selection : t.favorite }
    private var ready: Bool { c.isPreview || model.ready }

    var body: some View {
        VStack(spacing:0) {
            header.frame(height:60).background(Color(0xbaf9f4))
            if edit {
                options
            } else {
                ZStack {
                    Reef()
                    DMAnimation(c,fps:12) { seconds in
                        Bubbles(time:seconds)
                        school(seconds)
                    }
                    if t.quotes.isEmpty { message }
                }.frame(width:540,height:280)
                Group {
                    if let coin = Coin.find(selected), let q = t.quotes[selected] {
                        if alert || c.previewExample == "Alert" { editor(coin,q) }
                        else { detail(coin,q) }
                    } else { guide }
                }.frame(width:500,height:124)
            }
        }
        .frame(width:540,height:464)
        .background(Color.foam)
        .font(.round(13))
        .foregroundStyle(Color.ink)
        .buttonStyle(.plain)
        .environment(\.colorScheme,.light)
        .task { if !c.isPreview && !model.ready { await model.load() } }
    }

    private var header: some View {
        HStack(spacing:10) {
            Image(systemName:"sun.max.fill").font(.system(size:23,weight:.bold)).foregroundStyle(Color(0xffa220))
            Text("Coin Aquarium").font(.round(22,.heavy))
            Spacer()
            Menu {
                ForEach(Money.codes,id:\.self) { code in
                    Button {
                        model.tank.setCurrency(code)
                        model.save()
                        alert = false
                        if !editing { Task { await model.load() } }
                    } label: {
                        if t.currency == code { Label(code,systemImage:"checkmark") }
                        else { Text(code) }
                    }
                }
            } label: {
                HStack(spacing:5) {
                    Text(t.currency)
                    Image(systemName:"chevron.down").font(.round(11))
                }.frame(width:72,height:32).background(.white.opacity(0.8),in:Capsule())
            }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize().disabled(!ready)
            Button {
                editing.toggle()
                alert = false
                if !editing { Task { await model.load() } }
            } label: {
                Label(edit ? "Done" : "Edit fish",systemImage:edit ? "checkmark" : "slider.horizontal.3")
                    .frame(width:100,height:32).foregroundStyle(.white).background(Color.ink,in:Capsule())
            }.disabled(!ready)
        }.padding(.horizontal,20)
    }

    private var options: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Choose up to five fish  ·  \(t.ids.count) of 5").font(.round(17))
            Text("Removing a fish clears its alerts. Other currencies’ alerts pause.").font(.round(12,.medium))
            ScrollView {
                LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:8),count:3),spacing:8) {
                    ForEach(Coin.list) { coin in
                        let on = t.ids.contains(coin.id)
                        Button {
                            model.tank.toggle(coin.id)
                            model.save()
                        } label: {
                            HStack(spacing:7) {
                                Image(systemName:on ? "checkmark.circle.fill" : "circle").font(.round(17))
                                VStack(alignment:.leading,spacing:1) {
                                    Text(coin.ticker).font(.round(14))
                                    Text(coin.name).font(.round(11,.medium))
                                }
                                Spacer(minLength:0)
                            }.padding(.horizontal,10).frame(height:44)
                                .foregroundStyle(on ? .white : Color.ink)
                                .background(on ? Color.ocean : Color.aqua,in:RoundedRectangle(cornerRadius:11))
                        }.disabled(!on && t.ids.count >= 5)
                    }
                }.padding(.trailing,6)
            }
        }.padding(.horizontal,20).padding(.vertical,16)
    }

    private func school(_ seconds: Double) -> some View {
        let tank = t
        let coins = tank.coins
        let span = min(154.0,510/Double(max(1,coins.count)))
        let cap = tank.quotes.values.compactMap(\.cap).max() ?? 1
        return ZStack {
            ForEach(Array(coins.enumerated()),id:\.element.id) { i,coin in
                if let q = tank.quotes[coin.id] {
                    let width = Swim.width(q.cap,maximum:cap)
                    let offset = Swim.offset(q.change,time:seconds,lane:i)
                    let x = 270 + (Double(i)-Double(coins.count-1)/2)*span
                    let active = selected == coin.id || over == coin.id
                    let watch = tank.watch(coin.id)
                    Button {
                        selection = coin.id
                        alert = false
                    } label: {
                        VStack(spacing:2) {
                            Swimmer(index:tank.style(coin.id),time:seconds,left:i%2 == 1 || i == 4)
                                .frame(width:width,height:width*0.7)
                                .shadow(color:Color(0x002751).opacity(0.23),radius:3,y:4)
                                .scaleEffect(over == coin.id ? 1.07 : 1)
                            HStack(spacing:4) {
                                if coin.id == tank.favorite {
                                    Image(systemName:"star.fill").foregroundStyle(Color(0xffb020)).font(.round(11))
                                }
                                Text(coin.ticker)
                                if watch.reached != nil || watch.target != nil {
                                    Image(systemName:watch.reached != nil ? "bell.badge.fill" : "bell.fill").font(.round(11))
                                } else if let v = q.change, v != 0 {
                                    Image(systemName:v > 0 ? "arrow.up" : "arrow.down").font(.round(11,.heavy))
                                        .foregroundStyle(active ? Color.ocean : (v > 0 ? Color(0x8affd5) : Color(0xffbeaa)))
                                }
                            }.font(.round(12,.heavy))
                            .foregroundStyle(active ? Color.ink : .white)
                            .padding(.horizontal,9).frame(height:23)
                            .background(active ? .white : Color.ink,in:Capsule())
                        }
                        .frame(width:98,height:98)
                        .contentShape(Rectangle())
                    }
                    .accessibilityLabel(coin.name + " " + Money.change(q.change))
                    .onHover { inside in over = inside ? coin.id : "" }
                    .position(x:x+offset.width,y:130+offset.height)
                }
            }
        }.frame(width:540,height:280)
    }

    private var message: some View {
        let empty = t.ids.isEmpty
        let failed = !empty && (!t.reason.isEmpty || (!c.isPreview && !model.issue.isEmpty))
        return VStack(spacing:7) {
            Swimmer(index:0,time:0).frame(width:76,height:54)
            Text(empty ? "Room for new fish" : failed ? "Prices are resting" : "Filling the tank").font(.round(20,.heavy))
            Text(empty ? "Open Edit fish to choose your coins." : failed ? status(nil) : "Waiting for the first prices.").font(.round(13,.medium))
        }
        .padding(.horizontal,26).padding(.vertical,14)
        .background(Color.foam,in:RoundedRectangle(cornerRadius:22))
        .offset(y:-10)
    }

    private var guide: some View {
        HStack(spacing:18) {
            Swimmer(index:1,time:0,left:false).frame(width:84,height:63)
            VStack(alignment:.leading,spacing:5) {
                Text("Reading the water").font(.round(17))
                Text("Gains rise and losses sink over 24 hours.\nBigger fish have a larger market cap.").font(.round(14,.medium))
                Text("Select a fish for prices and alerts.").foregroundStyle(Color.ocean)
            }
            Spacer()
        }
    }

    private func status(_ q: Quote?) -> String {
        if !c.isPreview && !model.issue.isEmpty { return model.issue }
        if t.muted { return "Notifications off · Check bells here" }
        let age = q.map { Tank.age($0.time,now:.now) } ?? ""
        if let next = t.next {
            let f = DateFormatter()
            f.dateFormat = "HH:mm"
            return t.reason + " · Retry after " + f.string(from:next)
        }
        if !t.reason.isEmpty {
            let missing = t.coins.filter { t.quotes[$0.id] == nil }.map(\.ticker)
            return missing.isEmpty ? t.reason : "Missing " + missing.joined(separator:", ")
        }
        if t.paused { return "Other currencies’ alerts paused" }
        return (q?.stale(.now) == true ? "Saved · " : "") + age
    }

    private func detail(_ coin: Coin,_ q: Quote) -> some View {
        let favorite = t.favorite == coin.id
        let watch = t.watch(coin.id)
        let old = !t.reason.isEmpty
        return HStack(spacing:16) {
            VStack(alignment:.leading,spacing:4) {
                HStack(spacing:6) {
                    Text(coin.name).font(.round(16)).lineLimit(1).minimumScaleFactor(0.78)
                    Button {
                        model.tank.favorite = coin.id
                        model.save()
                    } label: {
                        Image(systemName:favorite ? "star.fill" : "star")
                            .font(.round(16)).foregroundStyle(favorite ? Color(0xf59b00) : Color.ocean).frame(width:23,height:23)
                    }.help(favorite ? "Dock favorite" : "Show on the Dock")
                }
                Text(Money.price(q.value,t.currency)).font(.round(27,.heavy)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.55)
                HStack(spacing:5) {
                    Text(Money.change(q.change)).foregroundStyle((q.change ?? 0) < 0 ? Color(0xb63752) : Color(0x007556))
                    Text("24h").foregroundStyle(Color.ocean)
                    if old { Text("· " + Tank.age(q.time,now:.now)).font(.round(11)) }
                }.font(.round(13)).lineLimit(1).minimumScaleFactor(0.85)
            }.frame(width:180,alignment:.leading)
            VStack(alignment:.leading,spacing:8) {
                Text("7 days · USD").font(.round(12)).foregroundStyle(Color.ocean)
                if q.week.count >= 2 {
                    WeekLine(values:q.week).frame(height:51)
                } else { Text("No history").frame(height:51) }
            }.frame(width:132)
            VStack(spacing:8) {
                Button { alert = true } label: {
                    Label(watch.reached != nil ? "Alert reached" : watch.target != nil ? "Edit alert" : "Set alert",systemImage:watch.reached != nil ? "bell.badge.fill" : "bell.fill")
                        .frame(width:141,height:34).background(Color(0xffda68),in:Capsule())
                }
                TimelineView(.periodic(from:.now,by:60)) { _ in Text(status(q)) }.font(.round(12,.semibold)).multilineTextAlignment(.center).foregroundStyle(Color.ocean).fixedSize(horizontal:false,vertical:true)
            }.frame(width:156)
        }
    }

    private func editor(_ coin: Coin,_ q: Quote) -> some View {
        let w = t.watch(coin.id)
        let k = t.key(coin.id)
        let v = Money.parse(w.text)
        let above = w.pendingAbove ?? w.above
        return VStack(spacing:9) {
            HStack {
                Text(coin.ticker + " alert · " + t.currency).font(.round(16))
                Text("Now " + Money.price(q.value,t.currency)).foregroundStyle(Color.ocean).lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                Button("Back") { alert = false }.frame(height:22)
            }
            HStack(spacing:8) {
                Button {
                    model.tank.watches[k,default:Watch()].pendingAbove = !above
                    model.save()
                } label: {
                    Label(above ? "At or above" : "At or below",systemImage:above ? "arrow.up" : "arrow.down")
                        .frame(width:122,height:32).background(Color.aqua,in:Capsule())
                }
                TextField("Target price",text:Binding(get:{w.text},set:{ raw in
                    model.tank.watches[k,default:Watch()].text = String(raw.prefix(25))
                    model.save()
                })).textFieldStyle(.roundedBorder).font(.round(15))
                if w.target != nil || w.reached != nil {
                    Button("Clear") { model.tank.watches[k] = nil; model.save(); alert = false }.frame(width:45,height:30)
                }
                Button {
                    guard let v else { return }
                    model.tank.watches[k] = Watch(above:above,text:w.text,target:v)
                    model.save()
                    alert = false
                } label: {
                    Text("Set alert").foregroundStyle(.white).frame(width:90,height:32).background(Color.ink,in:Capsule())
                }.disabled(v == nil).keyboardShortcut(.defaultAction)
            }
            HStack {
                if let reached = w.reached { Text("Reached " + Money.price(reached,t.currency)) }
                else if let goal = w.target { Text((w.above ? "Active ≥ " : "Active ≤ ") + Money.price(goal,t.currency)) }
                else { Text("One alert per fish and currency.") }
                Spacer()
                Text(v == nil && !w.text.isEmpty ? "Enter a positive price." : "Checked on refresh. Fires once.")
            }.font(.round(12,.medium)).foregroundStyle(Color.ocean).lineLimit(1).minimumScaleFactor(0.85)
        }
    }
}

struct WeekLine: View {
    let values: [Double]
    var body: some View {
        Canvas { g,s in
            guard let low = values.min(),let high = values.max(),values.count >= 2 else { return }
            var path = Path()
            var end = CGPoint.zero
            for (i,v) in values.enumerated() {
                let h = high > low ? (high-v)/(high-low) : 0.5
                end = CGPoint(x:4+(s.width-8)*Double(i)/Double(values.count-1),y:5+(s.height-10)*h)
                if i == 0 { path.move(to:end) } else { path.addLine(to:end) }
            }
            g.stroke(path,with:.color(Color(0x009cb7)),style:StrokeStyle(lineWidth:2,lineCap:.round,lineJoin:.round))
            g.fill(Path(ellipseIn:CGRect(x:end.x-3.5,y:end.y-3.5,width:7,height:7)),with:.color(Color.ocean))
        }
    }
}
