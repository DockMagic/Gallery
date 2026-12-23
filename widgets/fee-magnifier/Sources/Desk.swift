import SwiftUI
import DockMagicKit

struct KeyStyle: ButtonStyle {
    var fill: Color = .parchment
    var ink: Color = .ink
    var height: CGFloat = 32
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .padding(.horizontal, 10).frame(height: height)
            .foregroundStyle(ink)
            .background {
                RoundedRectangle(cornerRadius: 7)
                    .fill(fill.gradient)
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.23)))
                    .shadow(color: .black.opacity(0.22), radius: 1, y: 1)
            }
            .brightness(configuration.isPressed ? -0.13 : 0)
            .opacity(enabled ? 1 : 0.57)
            .contentShape(Rectangle())
    }
}

struct Rule: View {
    var body: some View {
        Canvas { ctx, size in
            var p = Path()
            p.move(to: CGPoint(x: 0,y: 1))
            p.addLine(to: CGPoint(x: size.width,y: 1))
            ctx.stroke(p, with: .color(.ink.opacity(0.4)), style: StrokeStyle(lineWidth: 1, dash: [4,3]))
        }.frame(height: 2)
    }
}

enum Panel: Equatable {
    case currencies(Bool), calendar, saved, details(Int), clear(Int), erase(UUID), cancel, reset
}

struct Desk: View {
    let c: PopupContext
    @ObservedObject var model = Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var selected = 0
    @FocusState var field: Int?
    @State var panel: Panel?
    @State var month = Days.first(Date())

    var display: Display {
        if c.isPreview { return .preview(c.previewState,c.previewExample) }
        return Display(sheet: model.sheet, phase: model.phase, rate: model.quote,
                       history: model.book.saved, editing: model.book.edit != nil)
    }
    var s: Sheet { display.sheet }
    var pair: Pair { s.pair }
    var currentPanel: Panel? {
        switch c.previewExample {
        case "Breakdown": return .details(0)
        case "Calendar": return .calendar
        case "History": return .saved
        case "Currencies": return .currencies(true)
        default: return panel
        }
    }
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x155951), .leather, Color(hex: 0x073c3b)], startPoint: .topLeading, endPoint: .bottomTrailing)
            RoundedRectangle(cornerRadius: 14).inset(by: 6)
                .stroke(Color.brass.opacity(0.45), style: StrokeStyle(lineWidth: 1,dash: [4,3]))
            VStack(spacing: 12) {
                header.frame(height: 38)
                controls.frame(height: 56)
                reference.frame(height: 62)
                receipts.frame(height: 348)
                footer.frame(height: 40)
            }
            .frame(width: 672)
            .disabled((!c.isPreview && !model.loaded && !model.readError) || currentPanel != nil)
            if let p = currentPanel { overlay(p) }
        }
        .frame(width: c.size.width,height: c.size.height)
        .environment(\.colorScheme,.light)
        .tint(.jade)
        .buttonStyle(KeyStyle())
        .lineLimit(1)
        .onChange(of: field) { _, new in if let new, new >= 0 { selected = new/3 } }
        .onChange(of: panel) { _, p in if p != nil { field = nil } }
    }

    var header: some View {
        HStack(spacing: 10) {
            Text("Fee Magnifier").font(.system(size: 27, weight: .bold, design: .serif)).foregroundStyle(Color.parchment)
            Spacer()
            if display.editing {
                Button("Cancel edit") { panel = .cancel }
            } else {
                Button { panel = .saved } label: {
                    Label("Saved (\(display.history.count))",systemImage: "books.vertical")
                }.disabled(model.readError)
            }
            Button {
                month = Days.first(s.day.flatMap(Days.date) ?? Date())
                panel = .calendar
            } label: {
                Label(s.day.map { Days.display($0) } ?? "Today · \(Days.display(model.today))", systemImage: "calendar")
            }.disabled(model.readError)
        }
    }
    func binding(_ key: WritableKeyPath<Sheet,String>) -> Binding<String> {
        Binding(get: { s[keyPath: key] }, set: { value in
            if value.utf8.count > 256 { model.message = "Please use a shorter entry (up to 256 bytes)."; return }
            model.change { $0[keyPath: key] = value }
        })
    }
    var longFields: Bool {
        s.offers.contains { $0.rate.count > 9 || $0.fee.count > 7 }
    }
    func input(_ title: String, _ hint: String, _ text: Binding<String>, _ index: Int, bad: Bool = false, dark: Bool = false) -> some View {
        let row = !dark && longFields
        let layout = row ? AnyLayout(HStackLayout(spacing:4)) : AnyLayout(VStackLayout(alignment:.leading,spacing:4))
        let count = text.wrappedValue.count
        let font: CGFloat = dark ? (count > 16 ? 12 : 17) : (row ? (count > 17 ? 10 : 12) : 14)
        return layout {
            Text(row && title == "Offered rate" ? "Rate" : title)
                .font(.system(size:row ? 11 : 12,weight:.semibold)).foregroundStyle(dark ? Color.mint : .ink)
                .frame(width:row ? 54 : nil,alignment:.leading)
            TextField(title, text: text, prompt: Text(hint).foregroundColor(.ink.opacity(0.65)))
                .textFieldStyle(.plain).font(.system(size:font,weight:.medium)).monospacedDigit()
                .foregroundStyle(Color.ink).focused($field, equals: index)
                .padding(.horizontal,row ? 3 : 7).frame(height:dark ? 34 : row ? 24 : 30)
                .background(RoundedRectangle(cornerRadius: 6).fill(dark ? Color.parchment : .white.opacity(0.7)))
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(bad ? Color.rust : field == index ? .jade : .ink.opacity(0.3), lineWidth: bad || field == index ? 2 : 1))
                .help(text.wrappedValue.isEmpty ? title : text.wrappedValue)
        }
    }
    func currency(_ from: Bool) -> some View {
        let code = from ? pair.from : pair.to
        return VStack(alignment: .leading,spacing: 4) {
            Text(from ? "You send" : "They receive").font(.system(size: 12,weight: .semibold)).foregroundStyle(Color.mint)
            Button { panel = .currencies(from) } label: {
                HStack {
                    Text(code.isEmpty ? "Choose" : code)
                    Spacer(minLength: 3)
                    Image(systemName: "chevron.down").font(.system(size: 11,weight: .bold))
                }.frame(width: 78)
            }.buttonStyle(KeyStyle(height: 34)).help(Pair.name(code))
        }
    }
    var controls: some View {
        HStack(alignment: .bottom,spacing: 10) {
            input("Amount to send", "Enter amount", binding(\.amount), -1, bad: !s.amount.isEmpty && (s.value ?? 0) <= 0, dark: true)
            currency(true)
            Button {
                model.change { $0.pair = Pair(from: $0.pair.to, to: $0.pair.from) }
            } label: { Image(systemName:"arrow.left.arrow.right") }
                .buttonStyle(KeyStyle(fill:.mint,height:34)).disabled(!pair.valid).accessibilityLabel("Swap currencies")
            currency(false)
            VStack(alignment: .leading,spacing: 4) {
                Text("Flat fee").font(.system(size: 12,weight: .semibold)).foregroundStyle(Color.mint)
                HStack(spacing: 2) {
                    ForEach([false,true], id:\.self) { flag in
                        Button(flag ? "Deducted" : "On top") { model.change { $0.deducted = flag } }
                            .buttonStyle(KeyStyle(fill: s.deducted == flag ? .brass : .leather,
                                                  ink: s.deducted == flag ? .leather : .parchment,height: 32))
                    }
                }.padding(1).background(.black.opacity(0.4),in: RoundedRectangle(cornerRadius: 8))
            }
        }.disabled(model.readError)
    }
    var reference: some View {
        let d = display
        let cached = d.phase != .ready
        return HStack(spacing: 12) {
            if let r = d.rate {
                VStack(alignment: .leading,spacing: 3) {
                    Text((cached ? "Cached · " : "Daily ECB rate · ") + Days.display(r.day)).font(.system(size: 12,weight:.semibold))
                    Text("1 \(pair.from) = \(Figures.rate(r.rate)) \(pair.to)").font(.system(size: 19,weight:.bold,design:.serif))
                }.fixedSize()
                Rectangle().fill(Color.ink.opacity(0.24)).frame(width: 1,height: 34)
                VStack(alignment:.leading,spacing:3) {
                    Text("At the reference rate").font(.system(size:12,weight:.semibold))
                    Text((s.value ?? 0) > 0 ? "\(Figures.money((s.value ?? 0)*r.rate)) \(pair.to)" : "Enter an amount")
                        .font(.system(size:18,weight:.bold)).minimumScaleFactor(0.58)
                }
                Spacer(minLength: 0)
                if cached { Text(d.phase.label).font(.system(size: 12,weight:.bold)).foregroundStyle(Color.rust) }
            } else {
                VStack(alignment: .leading,spacing: 3) {
                    Text(d.phase.label).font(.system(size: 18,weight:.bold,design:.serif))
                    Text(guidance).font(.system(size: 13))
                }
                Spacer()
            }
            if d.phase == .locked {
                Button("Retry read") { Task { await model.load() } }
            } else if pair.valid && s.pin == nil && d.phase != .loading {
                Button { model.refresh() } label: {
                    Label(d.phase == .ready ? "Refresh" : "Retry",systemImage:"arrow.clockwise")
                }.buttonStyle(KeyStyle(fill:.ink,ink:.parchment))
            }
        }.foregroundStyle(Color.ink)
            .padding(.horizontal,14).frame(height: 62)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color.mint.gradient))
    }
    var guidance: String {
        switch display.phase {
        case .empty: "Choose both currencies, then enter the quoted rate for each offer."
        case .failed: "Check the date and currencies, then try fetching the daily reference again."
        case .offline: "Your draft stays here. Reconnect to check the reference rate."
        case .denied: "Allow network access to the rate service in settings, then retry."
        case .loading: "Your comparison will update when the daily reference arrives."
        case .locked: "Your comparisons are protected. Retry before making changes."
        case .ready: "Daily reference"
        }
    }
    func cost(_ index: Int) -> ResultLine? { s.result(index,display.rate) }

    func seal(_ index: Int) -> Seal {
        let offer = s.offers[index]
        if case .direction = s.rateWarning(index, display.rate) {
            return Seal(line:"Check", caption:"direction", magnitude:nil, color:.rust)
        }
        if let result = cost(index) {
            let pct = result.markup
            let text = Figures.percent(pct)
            return Seal(line: text.count > 8 ? "Details" : text, caption:"Markup",
                        magnitude: NSDecimalNumber(decimal:pct).doubleValue, color: pct > 0 ? .rust : .jade)
        }
        let problem = offer.problem(amount: s.value,deducted: s.deducted)
        let word = !offer.used ? "Add" : problem != nil ? "Check" : (s.value ?? 0) <= 0 ? "Enter" : "No"
        let label = !offer.used ? "offer" : problem != nil ? "inputs" : (s.value ?? 0) <= 0 ? "amount" : "reference"
        return Seal(line: word,caption:label,magnitude:nil,color: problem == nil ? .jade : .rust)
    }
    var receipts: some View {
        ZStack(alignment:.bottom) {
            HStack(spacing:12) {
                ForEach(0..<3,id:\.self) { i in receipt(i).frame(width:216,height:348) }
            }
            Inspection(focus: CGFloat(selected),seals: (0..<3).map(seal))
                .frame(width:672,height:166)
                .animation(reduced ? nil : .easeInOut(duration: 0.4), value:selected)
        }.disabled(model.readError)
    }
    func resultText(_ label: String,_ value: String,_ color: Color, compact: Bool = false) -> some View {
        let long = value.count > 24
        let number = long ? String(value.dropLast(4)).replacingOccurrences(of:",",with:"") : value
        return VStack(alignment:.leading,spacing:0) {
            Text(long ? label+" · "+value.suffix(3) : label).font(.system(size:compact ? 10 : 11.5,weight:.medium)).foregroundStyle(Color.ink)
            Text(number)
                .font(.system(size:compact ? 14 : 17,weight:.bold)).monospacedDigit().foregroundStyle(color)
                .minimumScaleFactor(0.6).help(value)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func receipt(_ i: Int) -> some View {
        let offer = s.offers[i]
        let title = ["A","B","C"][i]
        let issue = offer.problem(amount:s.value,deducted:s.deducted)
        let warning = s.rateWarning(i, display.rate)
        let result = cost(i)
        let quoted = result?.received ?? receivedWithoutReference(offer)
        return VStack(spacing:0) {
            HStack(spacing:6) {
                Button { selected = i; field = i*3+1 } label: {
                    Text(title).font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(Color.parchment)
                        .frame(width:25,height:25).background(Color.ink,in:Circle())
                }.buttonStyle(.plain).accessibilityLabel("Inspect offer "+title)
                TextField("Offer name", text: binding(\.offers[i].name), prompt: Text("Offer name").foregroundColor(.ink.opacity(0.68)))
                    .textFieldStyle(.plain).focused($field,equals:i*3)
                    .font(.system(size:15,weight:.bold,design:.serif)).foregroundStyle(Color.ink)
                    .help(offer.name.isEmpty ? "Give this offer a name" : offer.name)
                if offer.used {
                    Button { panel = .clear(i) } label: {
                        Image(systemName:"trash").frame(width:24,height:26).foregroundStyle(Color.rust)
                    }.buttonStyle(.plain).accessibilityLabel("Clear offer "+title)
                } else {
                    Button { selected = i; field = i*3 } label: {
                        Image(systemName:"pencil").foregroundStyle(Color.ink)
                            .frame(width:24,height:26).contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Name offer "+title).help("Edit offer name")
                }
            }.frame(height:40)
            let layout = longFields ? AnyLayout(VStackLayout(spacing:4)) : AnyLayout(HStackLayout(spacing:6))
            layout {
                input("Offered rate","Rate",binding(\.offers[i].rate),i*3+1,bad: !offer.rate.isEmpty && (offer.price ?? 0) <= 0)
                input(pair.valid ? "Fee · "+pair.from : "Flat fee","None",binding(\.offers[i].fee),i*3+2,bad: offer.charge == nil || (s.deducted && (offer.charge ?? 0) > 0 && (offer.charge ?? 0) >= (s.value ?? 0)))
                    .frame(width:longFields ? nil : 82)
            }.frame(height:52)
            Rule().padding(.vertical,5)
            VStack(spacing:3) {
                if let warning {
                    rateNotice(i, warning: warning, result: result, issue: issue)
                } else if let issue {
                    Text(issue).font(.system(size:12,weight:.bold)).foregroundStyle(Color.rust)
                } else if !offer.used {
                    Text("Enter an offered rate").font(.system(size: 14,weight:.semibold))
                    Text("Leave the fee blank if free.").font(.system(size: 12))
                } else if let quoted, pair.valid {
                    if let result {
                        Button { selected = i; panel = .details(i) } label: {
                            VStack(spacing:3) {
                                resultText("They receive",Figures.money(quoted)+" "+pair.to,.ink)
                                resultText("Total cost  ↗",Figures.money(result.cost)+" "+pair.from,result.cost > 0 ? .rust : .jade)
                            }.contentShape(Rectangle())
                        }.buttonStyle(.plain).help("See how the total cost is calculated")
                    } else {
                        Button { panel = .details(i) } label: {
                            resultText("They receive  ↗",Figures.money(quoted)+" "+pair.to,.ink)
                        }.buttonStyle(.plain)
                        Text("Cost needs a reference rate").font(.system(size:12))
                    }
                } else {
                    Text(!pair.valid ? "Choose both currencies" : "Enter the amount to send").font(.system(size:13,weight:.semibold))
                }
            }.foregroundStyle(Color.ink).frame(height:77)
            Button {
                selected = i
                if case .direction = warning { field = i*3+1 }
                else if let result, Figures.percent(result.markup).count > 8 { panel = .details(i) }
                else { field = i*3+1 }
            } label: { Color.clear.frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Rectangle()) }
                .buttonStyle(.plain).accessibilityLabel("Inspect \(title), \(seal(i).line) \(seal(i).caption)")
        }.padding(.horizontal,11).frame(width:216,height:348)
            .background {
                Paper().overlay(RoundedRectangle(cornerRadius:9).strokeBorder(selected == i ? Color.brass : .clear,lineWidth:2.6))
                    .overlay(alignment:.top) {
                        HStack {
                            Circle().frame(width:10,height:10).offset(x:-5)
                            Spacer()
                            Circle().frame(width:10,height:10).offset(x:5)
                        }.foregroundStyle(Color.leather).frame(height:10).offset(y:93)
                    }
            }
            .contentShape(Rectangle())
            .simultaneousGesture(TapGesture().onEnded { selected = i })
    }
    @ViewBuilder func rateNotice(_ i: Int, warning: RateWarning, result: ResultLine?, issue: String?) -> some View {
        switch warning {
        case .direction(let inverse):
            VStack(spacing: 7) {
                Text("Check direction · \(pair.to) per \(pair.from)")
                    .font(.system(size:13,weight:.bold)).foregroundStyle(Color.rust)
                    .minimumScaleFactor(0.9)
                Button {
                    selected = i
                    field = nil
                    model.change { $0.offers[i].rate = inverse }
                } label: {
                    HStack(spacing:5) {
                        if inverse.count <= 12 { Image(systemName:"arrow.triangle.2.circlepath") }
                        Text(inverse.count > 12 ? "Invert" : "Invert rate").font(.system(size:12,weight:.bold)).fixedSize()
                        Text(inverse).font(.system(size:12,weight:.medium)).monospacedDigit()
                    }.minimumScaleFactor(0.85)
                }.buttonStyle(KeyStyle(fill:.brass,height:32))
                    .help("Replace this offer’s rate with 1 divided by the entered rate")
            }
        case .quote(let percent):
            VStack(spacing:2) {
                Text(percent.count <= 4 ? "\(percent) from the reference · check the quote" : "\(percent) gap · check the quote")
                    .font(.system(size:11,weight:.bold).width(.condensed))
                    .foregroundStyle(Color.rust).minimumScaleFactor(0.91)
                    .help("\(percent) from the reference · check the quote")
                if let result {
                    Button { selected = i; panel = .details(i) } label: {
                        VStack(spacing:1) {
                            resultText("They receive", Figures.money(result.received)+" "+pair.to, .ink, compact:true)
                            resultText("Total cost  ↗", Figures.money(result.cost)+" "+pair.from,
                                       result.cost > 0 ? .rust : .jade, compact:true)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).help("See how the total cost is calculated")
                } else {
                    Text(issue ?? "Enter the amount to send").font(.system(size:12))
                }
            }
        }
    }

    func receivedWithoutReference(_ offer: Offer) -> Decimal? {
        guard let amount = s.value, amount > 0, let price = offer.price, let fee = offer.charge, !s.deducted || fee < amount else { return nil }
        return (s.deducted ? amount-fee : amount)*price
    }
    var footer: some View {
        HStack(spacing:8) {
            VStack(alignment:.leading,spacing:3) {
                Text("Daily reference rate · Small differences are normal.").foregroundStyle(Color.parchment)
                Text(note).foregroundStyle(Color.brass).minimumScaleFactor(0.86)
            }.font(.system(size:12,weight:.medium))
            Spacer(minLength:0)
            if model.savingFailed {
                Button("Retry save") { model.flush() }
            } else {
                if s.filled > 0 || !s.amount.isEmpty || s.day != nil || !pair.from.isEmpty || !pair.to.isEmpty {
                    Button("Clear") { panel = .reset }.disabled(model.readError)
                }
                Button(display.editing ? "Save changes" : "Save comparison") {
                    field = nil
                    model.save()
                    selected = 0
                }.buttonStyle(KeyStyle(fill: .brass,height:35))
                    .disabled(!s.complete || display.rate == nil || model.readError)
            }
        }
    }
    var note: String {
        if model.savingFailed { return "Changes are in memory only. Retry saving." }
        if !model.message.isEmpty { return model.message }
        if !s.amount.isEmpty && (s.value ?? 0) <= 0 { return "Use a positive amount with up to 15 digits and two decimals." }
        if s.offers.contains(where: { !$0.rate.isEmpty && ($0.price ?? 0) <= 0 }) {
            return "Rates allow up to 7 whole digits and 10 decimals."
        }
        if display.editing { return "Editing a saved comparison · Your current draft is separate." }
        if !pair.valid { return "Choose a pair to show its reference rate on the Dock." }
        if s.day != nil { return "Dated comparison · The Dock shows the latest daily rate." }
        return "Enter \(pair.to) per \(pair.from). Select a slip to magnify its markup."
    }
}
