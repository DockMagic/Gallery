import SwiftUI

extension Desk {
    func overlay(_ p: Panel) -> some View {
        ZStack {
            Color.leather.opacity(0.74).onTapGesture { panel = nil }
            VStack(spacing: 14) {
                HStack {
                    Text(panelTitle(p)).font(.system(size: 21,weight:.bold,design:.serif))
                    Spacer()
                    Button { panel = nil } label: { Image(systemName:"xmark").frame(width:14) }
                        .buttonStyle(KeyStyle(fill:.ink,ink:.parchment,height:28)).accessibilityLabel("Close")
                }
                Rule()
                switch p {
                case .currencies(let sending): currencies(sending)
                case .calendar: calendar
                case .saved: history
                case .details(let i): breakdown(i)
                case .clear(let i):
                    confirm("Remove this offer from the comparison?", "Remove offer") {
                        model.change { $0.offers[i] = Offer() }
                    }
                case .erase(let id):
                    confirm("Delete this dated comparison and all its offers?", "Delete comparison") {
                        var b = model.book
                        b.remove(id)
                        if model.commit(b) { panel = .saved }
                    }
                case .cancel:
                    confirm("Discard these edits and return to your draft?", "Discard edits") {
                        var b = model.book
                        b.edit = nil
                        model.commit(b)
                    }
                case .reset:
                    VStack(spacing: 14) {
                        Text("Clear the amount, date and all three offer fields?").font(.system(size:14))
                        HStack {
                            Button("Keep") { panel = nil }
                            Button("Clear entries") { clear(keepPair:true) }
                            if !display.editing {
                                Button("Clear pair too") { clear(keepPair:false) }.buttonStyle(KeyStyle(fill:.rust,ink:.parchment))
                            }
                        }
                    }
                }
            }
            .padding(20)
            .frame(width: p == .calendar ? 356 : p == .saved ? 590 : 500)
            .foregroundStyle(Color.ink)
            .background(Paper(radius:14))
        }
    }
    func clear(keepPair: Bool) {
        let previous = s
        let editing = display.editing
        model.change {
            $0 = Sheet()
            if keepPair { $0.pair = previous.pair; $0.deducted = previous.deducted }
            if editing { $0.day = model.today }
        }
        selected = 0
        panel = nil
    }

    func entry(_ title: String,_ value: String) -> some View {
        HStack {
            Text(title).font(.system(size:13,weight:.medium)).fixedSize()
            Spacer()
            Text(value).font(.system(size:15,weight:.bold)).monospacedDigit().minimumScaleFactor(0.68)
        }
    }

    @ViewBuilder func breakdown(_ i: Int) -> some View {
        if let r = display.rate, let result = cost(i), let amount = s.value, let fee = s.offers[i].charge {
            let sent = s.deducted ? amount-fee : amount
            let paid = s.deducted ? amount : amount+fee
            let from = " "+pair.from, to = " "+pair.to
            entry("Daily ECB rate · "+Days.display(r.day),Figures.number(r.rate,places:12)+to+" per "+pair.from)
            entry("At the reference rate",Figures.money(result.benchmark)+to)
            entry("Amount converted",Figures.money(sent)+from)
            entry("They receive",Figures.money(result.received)+to)
            entry("You pay",Figures.money(paid)+from)
            Rule()
            entry("Hidden markup",Figures.percent(result.markup))
            entry("Cost of rate difference",Figures.money(result.cost-fee)+from)
            entry(s.deducted ? "Flat fee deducted" : "Flat fee on top",Figures.money(fee)+from)
            entry("Total cost",Figures.money(result.cost)+from).foregroundStyle(Color.rust)
            Text("Markup is the gap between the reference and offered rates as a percentage of the reference. Total cost is what you pay minus the payout converted back at the reference rate. A negative cost means you beat the reference.").font(.system(size:13)).lineLimit(nil).fixedSize(horizontal:false,vertical:true)
        } else {
            if let payout = receivedWithoutReference(s.offers[i]) {
                entry("They receive",Figures.money(payout)+" "+pair.to)
            }
            Text("The rate is unavailable. Return to your offers to retry.")
        }
    }

    func panelTitle(_ p: Panel) -> String {
        switch p {
        case .currencies(let sending): sending ? "Sending currency" : "Receiving currency"
        case .saved: "Saved comparisons"
        case .details: "Cost breakdown"
        case .calendar: "Offer date"
        case .erase: "Delete comparison"
        case .clear: "Remove offer"
        case .cancel: "Cancel edit"
        case .reset: "Clear comparison"
        }
    }
    func confirm(_ question: String, _ action: String, apply: @escaping () -> Void) -> some View {
        VStack(spacing:18) {
            Text(question).font(.system(size:14)).lineLimit(2)
            HStack {
                Button("Keep") { panel = nil }
                Button(action) { panel = nil; apply() }.buttonStyle(KeyStyle(fill:.rust, ink:.parchment))
            }
        }
    }
    func currencies(_ sending: Bool) -> some View {
        let other = sending ? pair.to : pair.from
        return LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:4) {
            ForEach(Pair.codes,id:\.self) { code in
                let current = code == (sending ? pair.from : pair.to)
                Button {
                    model.change { if sending { $0.pair.from = code } else { $0.pair.to = code } }
                    panel = nil
                } label: {
                    HStack(spacing:6) {
                        Text(code).font(.system(size:13,weight:.bold,design:.monospaced))
                        Text(Pair.name(code)).font(.system(size:12)).minimumScaleFactor(0.87)
                        Spacer(minLength:0)
                    }.frame(maxWidth:.infinity)
                }.buttonStyle(KeyStyle(fill: current ? .brass : .mint,height:26)).disabled(code == other)
            }
        }
    }
    var calendar: some View {
        let now = Date()
        let first = Days.first(month)
        let cal = Days.calendar
        let offset = (cal.component(.weekday,from:first)+5)%7
        let count = cal.range(of:.day,in:.month,for:first)?.count ?? 0
        return VStack(spacing:10) {
            HStack {
                Button { month = Days.first(month,offset:-1) } label: { Image(systemName:"chevron.left") }
                    .disabled(Days.key(first) <= "1999-01-01").accessibilityLabel("Previous month")
                Spacer()
                Text(Days.display(Days.key(first), monthOnly:true)).font(.system(size:16,weight:.bold))
                Spacer()
                Button { month = Days.first(month,offset:1) } label: { Image(systemName:"chevron.right") }
                    .disabled(first >= Days.first(now)).accessibilityLabel("Next month")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:3),count:7),spacing:5) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { Text($0).font(.system(size:12,weight:.bold)) }
                ForEach(0..<(offset+count),id:\.self) { i in
                    if i < offset { Color.clear.frame(height:30) }
                    else if let d = cal.date(byAdding:.day,value:i-offset,to:first) {
                        let day = Days.key(d)
                        let on = day == (s.day ?? model.today)
                        Button { selectDate(day) } label: { Text(String(i-offset+1)).frame(width:19) }
                            .buttonStyle(KeyStyle(fill:on ? .brass : .mint,height:30))
                            .disabled(day > Days.key(now) || day < "1999-01-04")
                    }
                }
            }
            Text("Uses the latest published rate on or before that day.").font(.system(size:12)).lineLimit(2)
            Button("Today") { selectDate(Days.key(now)) }.buttonStyle(KeyStyle(fill:.ink,ink:.parchment))
        }
    }
    func selectDate(_ day: String) {
        let fixed = display.editing || day != Days.key(Date())
        model.change { $0.day = fixed ? day : nil }
        panel = nil
    }
    @ViewBuilder var history: some View {
        if display.history.isEmpty {
            MiniGlass(position:0.5,mark:"%").frame(width:140,height:96)
            Text("No saved comparisons yet").font(.system(size:18,weight:.bold,design:.serif))
            Text("Enter an offer and choose Save comparison to keep it here.")
        } else {
            ScrollView {
                LazyVStack(spacing:12) {
                    ForEach(display.history) { record in
                        let sheet = record.sheet
                        VStack(alignment:.leading,spacing:6) {
                            HStack {
                                Text(sheet.day.map { Days.display($0) } ?? "Undated").font(.system(size:15,weight:.semibold))
                                Text(sheet.pair.title).font(.system(size:14,weight:.bold))
                                Spacer()
                                Button("View & edit") {
                                    var b = model.book
                                    b.edit = record
                                    if model.commit(b) { selected = sheet.offers.firstIndex(where:\.used) ?? 0; panel = nil }
                                }.buttonStyle(KeyStyle(fill:.ink,ink:.parchment))
                                Button("Delete") { panel = .erase(record.id) }.buttonStyle(KeyStyle(fill:.rust,ink:.parchment))
                            }
                            Text("\(sheet.amount) \(sheet.pair.from) · \(sheet.filled) \(sheet.filled == 1 ? "offer" : "offers")").font(.system(size:14,weight:.semibold))
                            ForEach(sheet.offers.indices,id:\.self) { i in
                                let offer = sheet.offers[i]
                                if offer.used {
                                    HStack {
                                        Text(offer.name.isEmpty ? "Offer "+["A","B","C"][i] : offer.name).truncationMode(.tail)
                                        Spacer()
                                        if let result = sheet.result(i,sheet.pin) {
                                            Text("Total cost  \(Figures.money(result.cost)) \(sheet.pair.from)").layoutPriority(1)
                                        }
                                    }.font(.system(size:13)).monospacedDigit()
                                }
                            }
                        }.padding(12).background(Color.mint.opacity(0.7),in:RoundedRectangle(cornerRadius:9))
                    }
                }.padding(.trailing,10)
            }.frame(height:min(416, CGFloat(display.history.count)*150))
        }
    }
}
