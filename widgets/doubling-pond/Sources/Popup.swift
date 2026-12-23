import SwiftUI
import DockMagicKit

struct Dial:View {
    @Binding var rate:Double?
    var released: () -> Void
    @Environment(\.dmTheme) var t
    var body:some View {
        let f = ((rate ?? 0.5)-0.5)/19.5
        ZStack {
            Circle().trim(from:0,to:0.75).stroke(t.hue(.teal,.track),style:StrokeStyle(lineWidth:9,lineCap:.round)).rotationEffect(.degrees(135))
            Circle().trim(from:0,to:f*0.75).stroke(t.hue(.teal,.mark),style:StrokeStyle(lineWidth:9,lineCap:.round)).rotationEffect(.degrees(135))
            Circle().fill(t.primaryText).frame(width:14,height:14).offset(y:-59).rotationEffect(.degrees(270*f-135))
            VStack(spacing:2) {
                Text(rate.map { Scenario.number($0)+"%" } ?? "Drag")
                    .font(.system(size:22,weight:.bold))
                Text("Yearly rate").font(.system(size:12))
            }
            HStack { Text("0.5%"); Spacer(); Text("20%") }.font(.system(size:11,weight:.medium)).padding(.horizontal,6).offset(y:57)
        }.frame(width:118,height:118).padding(8)
        .background {
            ZStack {
                ForEach(0..<3) { i in
                    Circle().stroke(t.hue(.teal,.mark).opacity(0.26-Double(i)*0.06),lineWidth:1)
                        .padding(-CGFloat(i)*6)
                }
                Circle().fill(RadialGradient(colors:[t.hue(.teal,.track),t.surface], center:.center,startRadius:0,endRadius:66))
            }
        }
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance:0).onChanged { v in
            let x = v.location.x-67, y = v.location.y-67
            guard hypot(x,y)>28 else { return }
            let angle = atan2(Double(x),Double(-y))*180 / Double.pi
            if abs(angle) > 148 { return }
            let next = Scenario.snap(0.5+(angle+135)*19.5/270)
            if rate != next { rate = next }
        }.onEnded { _ in released() })
        .accessibilityElement(children:.ignore).accessibilityLabel("Yearly rate")
        .accessibilityValue(rate.map { Scenario.number($0)+" percent" } ?? "Unset")
        .accessibilityAdjustableAction { dir in rate = Scenario.snap((rate ?? 0.5)+(dir == .increment ? 0.1 : -0.1)) }
    }
}

struct PondPopup:View {
    let c:PopupContext
    @ObservedObject var store = PondStore.shared
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var start = 0
    @State private var wave = UUID()
    var body:some View {
        let (s,status) = store.display(c.isPreview,c.previewState,c.previewExample)
        let binding = Binding(get:{ c.isPreview ? s : store.value },set:{ store.update($0) })
        VStack(spacing:14) {
            HStack {
                Text("Doubling Pond").font(DMDesign.popupTitle)
                Spacer()
                if status == .unsaved { Button("Retry save"){ store.update(s) } }
                Toggle("Inflation",isOn:binding.inflation).toggleStyle(.switch).controlSize(.small)
                    .disabled(status == .loading || status == .failed)
            }
            if status == .loading || status == .failed {
                Spacer()
                Lilies(step:0).frame(width:120,height:90)
                Text(status == .loading ? "Opening the pond…" : "Couldn’t read saved settings. They’re unchanged.")
                if status == .failed { Button("Try again"){ store.reload() } }
                Spacer()
            } else {
                HStack(spacing:18) {
                    Dial(rate:binding.rate) { wave = UUID() }.padding(.horizontal,12)
                    VStack(alignment:.leading,spacing:12) {
                        Text(s.inflation ? "Time to halve buying power" : "Time to double your money").font(.system(size:15,weight:.semibold))
                        HStack(spacing:12) {
                            metric("Rule of 72",s.estimate,"72 ÷ rate (%)",false)
                            metric("Exact",s.period,"ln 2 ÷ ln(1 + r)",true)
                        }
                        Text("r is the annual rate as a decimal.").foregroundStyle(t.secondaryText)
                    }
                }
                HStack(spacing:10) {
                    Text("Age in \(String(s.anchor ?? store.year))")
                    TextField("Age",text:Binding(get:{s.age},set:{ raw in
                        var next = store.value
                        next.age = raw
                        next.anchor = raw.isEmpty ? nil : s.anchor ?? store.year
                        store.update(next)
                    })).frame(width:62)
                    Spacer()
                    Text("Target year")
                    TextField("Year",text:binding.target).frame(width:82)
                }.textFieldStyle(.roundedBorder)
                timeline(s)
            }
        }.font(.system(size:13,weight:.medium)).monospacedDigit()
        .foregroundStyle(t.primaryText).padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Water())
    }
    func metric(_ title:String,_ value:Double?,_ formula:String,_ exact:Bool) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title)
            Text(value.map { Scenario.number($0)+" yrs" } ?? "—").font(.system(size:22,weight:.bold))
                .foregroundStyle(exact ? t.hue(.teal,.text) : t.primaryText)
            Text(formula).font(.system(size:12)).foregroundStyle(t.secondaryText)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func power(_ i:Int) -> String {
        if i < 10 { return String(1 << i) }
        let digits = Array("⁰¹²³⁴⁵⁶⁷⁸⁹")
        return "2"+String(String(i).compactMap { $0.wholeNumberValue.map { digits[$0] } })
    }
    func timeline(_ s:Scenario) -> some View {
        let year = store.year
        let age = s.currentAge(year)
        let count = s.count(year)
        let last = max(0,(count ?? 0)-4)
        let first = min(start,last)
        let noun = s.inflation ? "halving" : "doubling"
        let title = count.map { "\($0) full "+noun+($0 == 1 ? "" : "s")+" in \(s.horizon(year) ?? 0) years" }
        return VStack(spacing:8) {
            HStack {
                Text(title ?? (s.rate == nil ? "Drag the dial to grow the pond" : "Choose a target year")).font(.system(size:15,weight:.semibold))
                Spacer()
                if last > 0 {
                    Button { start = max(0,first-4) } label:{ Image(systemName:"chevron.left").frame(width:22,height:20) }.disabled(first == 0).accessibilityLabel("Earlier periods")
                    Button { start = min(last,first+4) } label:{ Image(systemName:"chevron.right").frame(width:22,height:20) }.disabled(first == last).accessibilityLabel("Later periods")
                }
            }.frame(height:26)
            ZStack {
                Color.clear
                if let p = s.period, let count {
                    HStack(spacing:0) {
                        ForEach(first...min(first+4,count),id:\.self) { i in
                            let time = Double(i)*p
                            let amount = power(i)
                            VStack(spacing:3) {
                                Text(i == 0 ? "Now" : "+"+Scenario.number(time)+" yrs")
                                WavePads(step:i,column:i-first,instant:c.isPreview || reduced)
                                    .id(wave).frame(height:142)
                                if count > 5 {
                                    Text(i > 5 ? "×"+power(i-5)+" each" : "×1 each").font(.system(size:11)).lineLimit(1).minimumScaleFactor(0.9)
                                }
                                Text(s.inflation && i>0 ? "1/"+amount : amount+"×").font(.system(size:15,weight:.bold))
                                if let age { Text(Scenario.ageLabel(age,elapsed:time)).foregroundStyle(t.hue(.teal,.text)) }
                            }.frame(maxWidth:.infinity)
                        }
                    }.padding(.horizontal,2)
                } else {
                    VStack {
                        WavePads(step:0,column:0,instant:c.isPreview || reduced).id(wave).frame(height:154)
                        Text("One lily pad marks the starting point.")
                    }
                }
            }
            Text(!s.age.isEmpty && age == nil ? "Enter a whole age from 0 to 120." :
                s.horizon(year) == nil ? "Enter a year from \(String(year)) to \(String(year+120)). Age is optional." :
                s.rate == nil ? "Choose a yearly rate from 0.5% to 20%." :
                (s.inflation ? "Pads track prices. Fractions show buying power." : "Each step doubles the starting amount."))
                .font(.system(size:12)).foregroundStyle(t.primaryText)
        }.font(.system(size:12,weight:.medium))
        .onChange(of:count){ _,_ in start = 0 }
    }
}
