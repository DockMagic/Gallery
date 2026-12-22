import SwiftUI
import DockMagicKit

struct Panel: View {
    let c: PopupContext
    @ObservedObject var model = Dashboard.shared
    var body: some View {
        let list = c.isPreview ? (c.previewState == .failed ? [] : Garage.sample.meters) : model.garage.meters
        let empty = c.isPreview ? c.previewState == .empty : model.ready && list.isEmpty
        let loading = c.isPreview ? c.previewState == .loading : !model.ready
        let failed = c.isPreview ? c.previewState == .failed : model.storageError
        VStack(spacing:12) {
            HStack {
                Image(systemName:"gauge.with.dots.needle.50percent").foregroundStyle(brass)
                Text("Download Odometer").font(.system(size:19,weight:.bold,design:.rounded))
                Spacer()
                if failed { Text("Storage unavailable").foregroundStyle(brass) }
                else if !model.garage.draft.isEmpty, let message = model.garage.problem {
                    Text(message).foregroundStyle(brass)
                } else { Text("Weekly downloads").foregroundStyle(mint) }
            }
            HStack(spacing:8) {
                Picker("Registry",selection:$model.garage.source) {
                    ForEach(Registry.allCases,id:\.self) { Text($0.rawValue) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:116)
                TextField("Package name",text:Binding(get:{ model.garage.draft },set:{ model.garage.draft = String($0.prefix(215)) }))
                    .font(.system(size:14)).textFieldStyle(.plain).padding(8)
                    .background(.black.opacity(0.45),in:RoundedRectangle(cornerRadius:7))
                    .onSubmit { model.add() }
                Button { model.add() } label: {
                    Label("Add",systemImage:"plus").font(.system(size:13,weight:.bold)).padding(.horizontal,12).frame(height:32)
                        .foregroundStyle(.black).background(brass,in:RoundedRectangle(cornerRadius:7))
                }.disabled(model.garage.problem != nil)
            }.disabled(!model.ready && !c.isPreview)
            if empty || loading || (failed && list.isEmpty) {
                VStack(spacing:18) {
                    Spacer()
                    Image(systemName:failed ? "exclamationmark.triangle" : loading ? "hourglass" : "shippingbox")
                        .font(.system(size:44,weight:.light)).foregroundStyle(brass)
                    Wheels(value:0).frame(width:250,height:52).opacity(0.65)
                    Text(failed ? "Couldn’t load packages" : loading ? "Loading packages" : "Track your first package")
                        .font(.system(size:20,weight:.bold,design:.rounded))
                    Text(failed ? "Check access and try again." : loading ? "Gathering daily download counts." : "Choose a registry, enter a public package name\nand press Return to start the counter.")
                        .multilineTextAlignment(.center).font(.system(size:14)).lineSpacing(4)
                    if failed { Button("Retry") { Task { await model.load() } }.foregroundStyle(mint) }
                    Spacer()
                    Label("Weekly records earn trophies",systemImage:"trophy.fill").foregroundStyle(brass).padding(.bottom,22)
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(.black.opacity(0.26),in:RoundedRectangle(cornerRadius:14))
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        VStack(spacing:12) {
                            ForEach(list) { meter in
                                Instrument(m:meter,busy:model.busy.contains(meter.id))
                                    .frame(height:list.count == 1 ? 415 : 202).id(meter.id)
                            }
                        }.padding(.vertical,2)
                    }.scrollIndicators(.hidden).onChange(of:list.first?.id) { _,id in
                        if let id { reader.scrollTo(id,anchor:.top) }
                    }
                }
            }
        }.padding(16).foregroundStyle(ivory).font(.system(size:12,weight:.medium)).buttonStyle(.plain)
            .background(LinearGradient(colors:[leather,Color(white:0.045)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .task { if !c.isPreview { await model.load() } }
    }
}

struct Instrument: View {
    let m: PackageMeter
    let busy:Bool
    @State private var selected:Int?
    var body: some View {
        VStack(spacing:7) {
            HStack(spacing:7) {
                Text(m.source.rawValue).font(.system(size:11,weight:.bold)).foregroundStyle(mint)
                Text(m.name).font(.system(size:15,weight:.bold)).lineLimit(1).truncationMode(.middle).help(m.name)
                Spacer()
                if let error = m.error { Text(error).foregroundStyle(brass).fixedSize() }
                if busy || m.error != nil {
                    Button { Task { await Dashboard.shared.fetch(m) } } label: {
                        Image(systemName:busy ? "hourglass" : "arrow.clockwise").frame(width:22,height:22)
                    }.disabled(busy).accessibilityLabel("Retry")
                }
                Button { Dashboard.shared.garage.meters.removeAll { $0.id == m.id } } label: {
                    Image(systemName:"xmark.circle").font(.system(size:15)).frame(width:22,height:22)
                }.help("Remove package").accessibilityLabel("Remove "+m.name)
            }
            if let r = m.report {
                HStack(spacing:12) {
                    Wheels(value:r.week).frame(height:44)
                    VStack(alignment:.trailing,spacing:2) {
                        Text(r.change.count > 10 && r.change != "Up from zero" ? ">1M%" : r.change).help(r.change).foregroundStyle(r.week >= r.previous ? mint : brass)
                            .font(.system(size:16,weight:.bold)).monospacedDigit()
                        Text("vs prior week").font(.system(size:11))
                    }.frame(minWidth:98).fixedSize()
                }
                let dates = r.labels()
                let peak = max(1,r.days.max() ?? 1)
                GeometryReader { g in
                    HStack(alignment:.bottom,spacing:0) {
                        ForEach(r.days.indices,id:\.self) { i in
                            RoundedRectangle(cornerRadius:2)
                                .fill(selected == i ? ivory : i >= 23 ? brass : mint.opacity(0.71))
                                .frame(height:max(2,g.size.height*CGFloat(r.days[i])/CGFloat(peak)))
                                .opacity(r.days[i] == 0 ? 0.15 : 1)
                                .padding(.horizontal,1.5)
                                .accessibilityLabel("\(dates[i]), \(r.days[i]) downloads")
                        }
                    }.frame(width:g.size.width,height:g.size.height,alignment:.bottom)
                    .contentShape(Rectangle()).onContinuousHover { phase in
                        if case .active(let p) = phase { selected = min(29,max(0,Int(p.x*30/g.size.width))) }
                        else { selected = nil }
                    }
                }
                HStack {
                    Text(dates.first ?? "")
                    Spacer()
                    if let i = selected { Text("\(dates[i])  ·  \(r.days[i]) downloads").foregroundStyle(mint) }
                    else { Text("Daily downloads").foregroundStyle(mint) }
                    Spacer()
                    Text((m.error == nil ? "" : "Saved ") + (dates.last ?? ""))
                }.font(.system(size:11))
                HStack(spacing:0) {
                    ForEach(goals,id:\.self) { goal in
                        let (n,s) = compact(goal,limit:goal < 1000 ? 3 : 1)
                        VStack(spacing:2) {
                            Image(systemName:m.record >= goal ? "trophy.fill" : "trophy")
                            Text(String(n)+s).font(.system(size:10,weight:.bold))
                        }.frame(maxWidth:.infinity).foregroundStyle(m.record >= goal ? brass : Color(white:0.63))
                    }
                }.help("Best seven days: \(m.record) downloads").padding(.vertical,4)
                    .background(.black.opacity(0.42),in:RoundedRectangle(cornerRadius:6))
            } else {
                Spacer()
                Image(systemName:m.error == nil ? "hourglass" : "shippingbox").font(.title).foregroundStyle(brass)
                Text(m.error == nil ? "Loading daily downloads" : "Check the name or retry the download count.")
                Spacer()
            }
        }.padding(.horizontal,13).padding(.vertical,10)
            .background(LinearGradient(colors:[Color(white:0.16),Color(white:0.075)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:13))
            .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(chrome,lineWidth:1.5))
    }
}
