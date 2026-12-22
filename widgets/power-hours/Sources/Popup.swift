import SwiftUI
import DockMagicKit

struct PowerHoursPopup: View {
    let c: PopupContext
    @ObservedObject private var model = PowerModel.shared
    @FocusState private var field: String?

    var body: some View {
        TimelineView(.periodic(from: Date.minuteStart, by: 60)) { tick in
            let book = c.isPreview ? Book.sample(c.previewState,c.previewExample) : model.book
            let plan = Schedule(book,now: c.isPreview ? Book.sampleNow : tick.date)
            let busy = c.isPreview ? c.previewState == .loading : model.loading
            let issue = c.isPreview ? (c.previewState == .failed ? "Update failed" : nil) : model.issue
            VStack(spacing: 0) {
                header(book, busy)
                hero(book,plan,busy)
                ForEach(0..<2,id: \.self) { i in
                    PriceChart(plan: plan, day: i, preview: c.isPreview, loading: busy, issue: issue) { date in
                        field = nil
                        model.book.start = date
                    } finished: {
                        model.save()
                    }
                }
                controls(book,plan)
                details(book,plan)
                footer(book,plan,busy,issue)
            }
            .lineLimit(1).font(Ink.font(12)).foregroundStyle(Ink.black)
            .buttonStyle(.plain)
            .padding(.horizontal,22).padding(.top,17).padding(.bottom,13)
            .frame(width: c.size.width,height: c.size.height)
            .background(Ink.paper)
            .environment(\.colorScheme,.light)
        }
    }

    private func header(_ book: Book, _ busy: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "bolt.fill").font(.system(size: 22,weight: .bold)).foregroundStyle(.white)
                .frame(width: 32,height: 32).background(Ink.red)
            Text("Power Hours").font(Ink.font(28)).tracking(-0.65)
            Spacer()
            HStack(spacing: 0) {
                ForEach(Market.allCases,id: \.self) { market in
                    let active = book.market == market
                    Button {
                        field = nil
                        model.choose(market)
                    } label: {
                        Text(market.rawValue).font(Ink.font(13)).frame(width: 82,height: 32)
                            .foregroundStyle(active ? Ink.paper : Ink.black)
                            .background(active ? Ink.black : Ink.paper)
                    }
                }
            }.overlay(Rectangle().strokeBorder(lineWidth: 1.5))
            Button {
                field = nil
                Task { await model.refresh(force: true) }
            } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 16,weight: .bold))
                    .frame(width: 32,height: 32).overlay(Rectangle().strokeBorder(lineWidth: 1.5))
            }.disabled(busy).help("Refresh prices").accessibilityLabel("Refresh prices")
        }.frame(height: 40)
    }

    private func hero(_ book: Book, _ plan: Schedule, _ busy: Bool) -> some View {
        let current = plan.rates[plan.current]
        let valid = book.tariff.valid
        let zone = book.market.format(plan.now,"HH:mm z")
        return HStack(alignment: .center,spacing: 12) {
            VStack(alignment: .leading,spacing: 0) {
                HStack(spacing: 7) {
                    Text("NOW").tracking(0.8)
                    Text(zone).foregroundStyle(Ink.gray)
                    if let current {
                        let level = plan.level(current)
                        Circle().fill(Ink.color(level)).frame(width: 10,height: 10).padding(.leading,4)
                        Text(level < 0.33 ? "Cheap" : level < 0.67 ? "Moderate" : "Expensive")
                    }
                }
                if let current {
                    HStack(alignment: .firstTextBaseline, spacing: 9) {
                        Text(priceText(current)).font(Ink.font(60)).tracking(-1.4).minimumScaleFactor(0.56)
                        Text(valid ? "¢/kWh" : "¢/kWh spot").font(Ink.font(16)).layoutPriority(1)
                    }.frame(height: 64)
                } else {
                    Text(busy ? "Loading prices" : "No price yet").font(Ink.font(31)).tracking(-1).frame(height: 54)
                }
            }.frame(maxWidth: .infinity,alignment: .leading)
            VStack(alignment: .leading,spacing: 6) {
                HStack(spacing: 12) {
                    entry("Surcharge", "¢/kWh",book,\.extra,121)
                    entry("Tax","%",book,\.tax,84)
                }
                Text(valid ? "Tax applies after the surcharge." : "Use 0–100. Showing spot prices.")
                    .foregroundStyle(valid ? Ink.gray : Ink.red).font(Ink.font(12,bold: false))
            }
        }.frame(height: 108)
    }

    private func entry(_ title: String, _ unit: String, _ book: Book,
                       _ key: WritableKeyPath<Tariff,String>, _ width: CGFloat) -> some View {
        let binding = Binding<String>(get: { book.tariff[keyPath:key] }, set: { value in
            model.book.tariff[keyPath:key] = String(value.prefix(9))
            model.save()
        })
        return VStack(alignment: .leading,spacing: 4) {
            Text(title)
            HStack(spacing: 2) {
                TextField("0",text: binding).textFieldStyle(.plain).focused($field,equals: title)
                    .font(Ink.font(16)).onSubmit { field = nil }.accessibilityLabel(title)
                Text(unit).foregroundStyle(Ink.gray).fixedSize()
            }.padding(.horizontal,8).frame(width: width,height: 32)
                .background(.white).overlay(Rectangle().strokeBorder(field == title ? Ink.red : Ink.line, lineWidth: 1.5))
        }
    }

    private func controls(_ book: Book, _ plan: Schedule) -> some View {
        VStack(spacing: 0) {
            Rectangle().frame(height: 1.5)
            HStack(spacing: 12) {
                Text("Run time").font(Ink.font(15))
                HStack(spacing: 0) {
                    stepper(-1,book)
                    Text(book.length == 1 ? "1 hour" : "\(book.length) hours").font(Ink.font(15)).frame(width: 78)
                    stepper(1,book)
                }.overlay(Rectangle().strokeBorder(lineWidth: 1.5))
                Spacer(minLength: 0)
                Text("Drag the block or").font(Ink.font(13,bold: false)).foregroundStyle(Ink.gray)
                Button {
                    field = nil
                    model.book.start = nil
                    model.save()
                } label: {
                    Label("Find cheapest",systemImage: "scope").font(Ink.font(14))
                        .frame(width: 146,height: 34).foregroundStyle(Ink.paper).background(Ink.black)
                }.disabled(plan.best == nil)
            }.frame(height: 56)
        }
    }

    private func stepper(_ delta: Int, _ book: Book) -> some View {
        Button {
            field = nil
            model.book.length = min(24,max(1,model.book.length + delta))
            model.save()
        } label: {
            Image(systemName: delta == 1 ? "plus" : "minus").font(.system(size: 14,weight: .bold))
                .frame(width: 34,height: 34).background(Ink.black.opacity(0.06))
        }.disabled(!(1...24).contains(book.length + delta))
            .accessibilityLabel(delta == 1 ? "Add one hour" : "Remove one hour")
    }

    private func details(_ book: Book, _ plan: Schedule) -> some View {
        let reminder = book.reminder.flatMap { $0.start > plan.now ? $0 : nil }
        let selection = plan.selected.map { AlertPlan(market: book.market,start: $0,length: book.length) }
        return HStack(spacing: 10) {
            VStack(alignment: .leading,spacing: 5) {
                if let start = plan.selected, let avg = plan.averages[start], let best = plan.best {
                    Text(plan.span(start)).font(Ink.font(25)).tracking(-0.35).minimumScaleFactor(0.63)
                    HStack(spacing: 8) {
                        Text(best == start ? "Cheapest start" : "Selected start")
                        Text("·   " + priceText(avg) + " ¢/kWh average").foregroundStyle(Ink.gray)
                    }.font(Ink.font(14))
                } else {
                    Text("No full run available").font(Ink.font(22))
                    Text(plan.rates.isEmpty ? "Choose a run time while you wait for prices." : "Try a shorter run or wait for new prices.")
                        .font(Ink.font(13,bold: false))
                }
            }
            Spacer(minLength: 0)
            Button {
                field = nil
                Task { await model.remind(reminder == nil ? selection : nil) }
            } label: {
                Label(reminder == nil ? "Remind me" : "Cancel reminder",systemImage: reminder == nil ? "bell.fill" : "bell.slash.fill")
                    .font(Ink.font(15)).frame(width: reminder == nil ? 146 : 176,height: 46)
                    .foregroundStyle(.white).background(reminder == nil ? Ink.red : Ink.black)
            }.disabled(model.scheduling || (reminder == nil && (selection == nil || !book.tariff.valid)))
        }
        .frame(height: 78).overlay(alignment: .top) { Rectangle().fill(Ink.line).frame(height: 1) }
    }

    private func footer(_ book: Book, _ plan: Schedule, _ busy: Bool, _ issue: String?) -> some View {
        let last = book.fetched[book.market]
        let minutes = max(0,Int(plan.now.timeIntervalSince(last ?? plan.now)/60))
        let age = minutes == 0 ? "just now" : minutes < 60 ? "\(minutes) min ago" : "\(minutes/60) h ago"
        let stamp = last == nil ? "" : (issue == nil && minutes < 90 ? "Updated " : "Cached ") + age
        return HStack(spacing: 5) {
            if let issue { Text(issue).foregroundStyle(Ink.red) }
            else if busy { Text("Refreshing") }
            else if last == nil { Text("Waiting for prices") }
            if !stamp.isEmpty { Text(stamp) }
            Spacer(minLength: 2)
            if let notice = model.notice, !c.isPreview {
                Text(notice).foregroundStyle(Ink.red)
            } else if let alert = book.reminder, alert.start > plan.now {
                Text("Reminder · " + alert.market.rawValue + " · " + alert.market.format(alert.start,"d MMM HH:mm z") + " · \(alert.length) h")
            } else {
                Text("Local market time · Prices in ¢/kWh")
            }
        }.font(Ink.font(12,bold: false)).foregroundStyle(Ink.gray).frame(height: 26)
    }
}
