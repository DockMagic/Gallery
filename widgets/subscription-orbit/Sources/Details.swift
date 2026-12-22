import SwiftUI

extension OrbitPopup {
    func list(_ b: Ledger) -> some View {
        let sorted = b.sorted(today,by:b.order,descending:b.reverse)
        return VStack(spacing:10) {
            HStack {
                Text("\(sorted.count) " + (sorted.count == 1 ? "subscription" : "subscriptions")).font(.headline)
                Spacer()
                Picker("Sort by",selection:Binding(get:{ b.order },set:{ value in
                    state.book.order = value
                    state.book.reverse = value == .price || value == .monthly
                    state.save()
                })) {
                    ForEach(Order.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                }.frame(width:192)
                Button { state.book.reverse.toggle(); state.save() } label: {
                    Image(systemName:b.reverse ? "arrow.down" : "arrow.up").frame(width:24,height:24)
                }.buttonStyle(.plain).accessibilityLabel("Reverse order")
            }.padding(.horizontal,6)
            ScrollView {
                VStack(spacing:6) {
                    ForEach(sorted) { plan in
                        Button { begin(plan) } label: {
                            HStack(spacing:8) {
                                Emblem(size:34,group:plan.group)
                                VStack(alignment:.leading,spacing:2) {
                                    Text(plan.name).fontWeight(.semibold).help(plan.name)
                                    Text(plan.group.rawValue).font(.caption).foregroundStyle(Color.foam)
                                }
                                Spacer(minLength:0)
                                VStack(alignment:.trailing,spacing:2) {
                                    Text(b.currency.money(plan.price)).fontWeight(.semibold).monospacedDigit()
                                    Text(b.order == .monthly ? "\(b.currency.money((plan.annual+6)/12)) / month" : plan.cycle.rawValue)
                                        .font(.system(size:12)).foregroundStyle(Color.foam)
                                }.fixedSize()
                                Text(plan.next(today).when(today)).font(.system(size:13,weight:.medium))
                                    .frame(width:92,alignment:.trailing).foregroundStyle(Color.tide)
                                Image(systemName:"chevron.right").font(.system(size:11)).foregroundStyle(Color.foam)
                            }.lineLimit(1).padding(.horizontal,12).frame(height:47)
                                .background(Color.deep,in:RoundedRectangle(cornerRadius:12))
                        }.buttonStyle(.plain)
                    }
                }.padding(.trailing,6)
            }
        }
    }
    func yearly(_ b: Ledger) -> some View {
        let groups = b.categories
        return VStack(spacing:12) {
            Metric(title:"Estimated yearly total",value:b.currency.money(b.annual))
            HStack(spacing:18) {
                ZStack {
                    Canvas { ctx,s in
                        let center = CGPoint(x:s.width/2,y:s.height/2)
                        var a = -Double.pi/2
                        for (group,value) in groups {
                            let arc = 2*Double.pi*Double(value)/Double(b.annual)
                            let gap = groups.count == 1 ? 0 : min(0.017,arc*0.1)
                            var path = Path()
                            path.addArc(center:center,radius:s.width/2-20,startAngle:.radians(a+gap),endAngle:.radians(a+arc-gap),clockwise:false)
                            ctx.stroke(path,with:.color(group.color),lineWidth:34)
                            a += arc
                        }
                    }
                    VStack(spacing:2) {
                        Text("\(b.plans.count)").font(.system(size:36,weight:.bold,design:.rounded))
                        Text(b.plans.count == 1 ? "plan" : "plans").foregroundStyle(Color.foam)
                    }
                }.frame(width:204,height:204)
                VStack(spacing:16) {
                    ForEach(groups,id:\.0) { group,amount in
                        HStack(spacing:6) {
                            Circle().fill(group.color).frame(width:10,height:10)
                            Text(group.rawValue)
                            Spacer(minLength:2)
                            Text(b.currency.money(amount)).monospacedDigit().fontWeight(.semibold)
                        }.lineLimit(1).minimumScaleFactor(0.8).font(.system(size:13))
                    }
                }
            }.padding(14).frame(maxHeight:.infinity).background(Color.deep,in:RoundedRectangle(cornerRadius:20))
            Text("Estimates use 52 weekly, 12 monthly, 4 quarterly or 1 yearly payment per plan.")
                .font(.system(size:12)).foregroundStyle(Color.foam).fixedSize(horizontal:false,vertical:true)
        }
    }
    func scenario(_ b: Ledger) -> some View {
        let off = c.isPreview ? Set(b.plans.prefix(2).map(\.id)) : state.off
        let savings = b.savings(off)
        return VStack(spacing:12) {
            HStack(spacing:12) {
                Metric(title:"Saved per month",value:b.currency.money((savings+6)/12),tint:.tide)
                Metric(title:"Saved per year",value:b.currency.money(savings),right:true)
            }
            HStack {
                Text("New monthly total").foregroundStyle(Color.foam)
                Text(b.currency.money((b.annual-savings+6)/12)).monospacedDigit().fontWeight(.semibold)
                Spacer()
                Button("Reset") { state.off = [] }.buttonStyle(ActionStyle()).disabled(off.isEmpty)
            }
            Text("Switch plans off to try a change. Your subscriptions and reminders stay as they are.")
                .font(.system(size:12)).foregroundStyle(Color.foam).fixedSize(horizontal:false,vertical:true)
            ScrollView {
                VStack(spacing:6) {
                    ForEach(b.sorted(today,by:.monthly,descending:true)) { plan in
                        HStack(spacing:8) {
                            Emblem(size:32,group:plan.group)
                            Text(plan.name).fontWeight(.medium).lineLimit(1).help(plan.name)
                                .strikethrough(off.contains(plan.id)).foregroundStyle(off.contains(plan.id) ? Color.foam : .ice)
                            Spacer()
                            Text("\(b.currency.money((plan.annual+6)/12)) / month").monospacedDigit().fixedSize()
                            Toggle(plan.name,isOn:Binding(get:{ !off.contains(plan.id) },set:{ active in
                                if active { state.off.remove(plan.id) } else { state.off.insert(plan.id) }
                            })).labelsHidden().toggleStyle(.switch)
                        }.padding(.horizontal,12).frame(height:49).background(Color.deep,in:RoundedRectangle(cornerRadius:12))
                    }
                }.padding(.trailing,6)
            }
        }
    }
    func field<T>(_ d: Draft,_ path: WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{ (state.book.draft ?? d)[keyPath:path] },set:{ value in
            guard var update = state.book.draft else { return }
            update[keyPath:path] = value
            update.name = String(update.name.prefix(80))
            update.price = String(update.price.prefix(32))
            state.book.draft = update
            state.save()
        })
    }
    func finish(_ plan: Plan? = nil,remove: UUID? = nil) {
        if let plan {
            if let i = state.book.plans.firstIndex(where:{ $0.id == plan.id }) { state.book.plans[i] = plan }
            else { state.book.plans.append(plan) }
            state.book.currency = state.book.draft?.currency ?? state.book.currency
            selected = plan.id
            page = (state.book.sorted(today,by:.date).firstIndex(of:plan) ?? 0)/8
        }
        if let remove {
            state.book.plans.removeAll { $0.id == remove }
            state.off.remove(remove)
            if state.book.plans.isEmpty { current = .orbit }
        }
        state.book.draft = nil
        confirmDelete = false
        state.save(syncAlerts:plan != nil || remove != nil)
    }

    func editor(_ d: Draft) -> some View {
        let original = book.plans.first { $0.id == d.editing }
        let plan = d.plan(today:today,original:original)
        return VStack(alignment:.leading,spacing:16) {
            HStack {
                Emblem(size:44,group:d.group)
                Text(original == nil ? "Add subscription" : "Edit subscription")
                    .font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                Text("Draft autosaves").font(.system(size:12)).foregroundStyle(Color.foam)
            }
            Grid(alignment:.leading,horizontalSpacing:18,verticalSpacing:18) {
                GridRow {
                    Text("Name")
                    TextField("Subscription name",text:field(d,\.name)).textFieldStyle(.roundedBorder)
                }
                GridRow {
                    Text("Price")
                    HStack {
                        TextField(d.currency.unit == 1 ? "0" : "0.00",text:field(d,\.price)).textFieldStyle(.roundedBorder)
                        if book.plans.isEmpty {
                            Picker("Currency",selection:field(d,\.currency)) {
                                ForEach(Currency.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                            }.labelsHidden().frame(width:84)
                        } else { Text(d.currency.rawValue) }
                    }
                }
                GridRow {
                    Text("Cycle")
                    Picker("Cycle",selection:field(d,\.cycle)) {
                        ForEach(Cycle.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.labelsHidden().pickerStyle(.segmented)
                }
                GridRow {
                    Text("Next charge")
                    DatePicker("Next charge",selection:Binding(get:{ d.start.date },set:{ date in
                        field(d,\.start).wrappedValue = Day(date)
                    }),displayedComponents:.date).datePickerStyle(.field).labelsHidden()
                }
                GridRow {
                    Text("Category")
                    Picker("Category",selection:field(d,\.group)) {
                        ForEach(Group.allCases,id:\.self) { Text($0.rawValue).tag($0) }
                    }.labelsHidden()
                }
            }.padding(20).background(Color.deep,in:RoundedRectangle(cornerRadius:18))
            if d.start < today {
                Text("Choose today or a future charge date.").foregroundStyle(Color.gold)
            } else if !d.price.isEmpty && d.currency.parse(d.price) == nil {
                Text(d.currency.unit == 1 ? "Enter a positive whole amount." : "Enter a positive price with up to two decimal places.").foregroundStyle(Color.gold)
            } else if let plan {
                Text("\(d.currency.money((plan.annual+6)/12)) per month · \(d.currency.money(plan.annual)) per year").foregroundStyle(Color.tide)
            } else {
                Text("Enter the price for one billing cycle.").foregroundStyle(Color.foam)
            }
            Spacer(minLength:0)
            HStack {
                if let original {
                    Button(confirmDelete ? "Confirm removal" : "Remove plan") {
                        if confirmDelete { finish(remove:original.id) } else { confirmDelete = true }
                    }.buttonStyle(.plain).foregroundStyle(Group.media.color)
                }
                Spacer()
                Button("Cancel") { finish() }.buttonStyle(ActionStyle())
                Button(original == nil ? "Add plan" : "Save changes") {
                    if let plan { finish(plan) }
                }.keyboardShortcut(.defaultAction).buttonStyle(ActionStyle(prominent:true))
                    .disabled(plan == nil).opacity(plan == nil ? 0.45 : 1)
            }
        }.padding(.vertical,10)
    }
}
