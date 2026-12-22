import SwiftUI
import DockMagicKit

struct ThenAndNowPopup: View {
    let c: PopupContext
    @ObservedObject private var model = WeatherStore.shared
    private var example: String? { c.isPreview ? c.previewExample : nil }
    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { clock in
            let preview = c.isPreview
            let city = preview ? (c.previewState == .empty ? nil : Exhibit.paris) : model.saved?.city
            let search = city == nil || (preview ? example == "City search" : model.editing)
            let failed = preview ? c.previewState == .failed : model.issue != nil
            let busy = preview ? c.previewState == .loading : model.busy
            let chart = preview ? (failed || busy ? nil : Exhibit.chart(example)) : model.saved?.chart
            let old = preview ? example == "Saved forecast" : model.saved?.needsUpdate(clock.date) == true
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 12) {
                    Text("Then and Now").font(.system(size: 25, weight: .medium, design: .serif)).fixedSize()
                    Spacer(minLength: 0)
                    if let city {
                        Button {
                            model.editing.toggle()
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: search ? "chevron.left" : "magnifyingglass")
                                Text(search ? "Back" : city.label).lineLimit(1)
                            }
                            .font(.system(size: 13,weight: .medium))
                            .frame(height: 32).contentShape(Rectangle())
                        }.buttonStyle(.plain).help(search ? "Return to chart" : "Change city")
                    }
                }.frame(height: 32)
                if search {
                    CitySearch(demo: example == "City search")
                } else if let chart {
                    YearChart(chart: chart, preview: preview, example: example, stale: old,
                              status: busy ? "Updating…" : model.issue ?? "Saved forecast")
                        .id(chart.date.key(chart.date.year) + String(city?.id ?? 0))
                } else {
                    VStack(spacing: 14) {
                        Ribbon(colors: (0..<40).map { Ink.color(Double($0)/19.5-1) }).frame(height: 95)
                            .opacity(failed ? 0.42 : 1)
                        Text(failed ? "Couldn’t load the comparison" : "Gathering 40 years of highs…")
                            .font(.system(size: 19,weight: .medium, design: .serif)).padding(.top,8)
                        if failed {
                            Text(model.issue ?? "You’re offline. Check your connection.").foregroundStyle(Ink.muted)
                            Button("Try again") { Task { await model.load() } }.buttonStyle(.bordered)
                        }
                    }.frame(maxWidth: .infinity,maxHeight: .infinity)
                }
            }
            .padding(.horizontal,24).padding(.vertical,20)
            .frame(width: c.size.width,height: c.size.height,alignment: .topLeading)
            .foregroundStyle(Ink.black).background(.white)
            .environment(\.colorScheme,.light)
            .environment(\.locale, Locale(identifier: "en_US"))
            .tint(Ink.cold)
        }
    }
}

struct CitySearch: View {
    let demo: Bool
    @ObservedObject private var model = WeatherStore.shared
    @FocusState private var focused: Bool
    var body: some View {
        let results = demo ? [Exhibit.paris,City(id: 1,name: "Paris",admin1: "Texas", country: "United States",latitude: 33,longitude: -95,timezone: "America/Chicago")] : model.cities
        VStack(alignment: .leading, spacing: 12) {
            Text("Find a city").font(.system(size: 15, weight: .semibold))
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(Ink.muted)
                TextField("City name",text: demo ? .constant("Paris") : $model.query)
                    .textFieldStyle(.plain).focused($focused).onSubmit { model.search() }
                Button(model.searching ? "Searching…" : "Search") { model.search() }
                    .buttonStyle(.plain).fontWeight(.semibold).disabled(model.searching)
            }.padding(.horizontal,12).frame(height:42)
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Ink.rule))
            if let message = model.searchIssue { Text(message).foregroundStyle(Ink.warm) }
            if results.isEmpty {
                Spacer()
                Ribbon(colors: (0..<40).map { Ink.color(Double($0)/19.5-1) }).frame(height: 110)
                Text("One date, forty years").font(.system(size: 21, design: .serif)).padding(.top,4)
                Text("Choose a city to compare today’s forecast high with the same date in years past.")
                    .font(.system(size: 14)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(spacing: 0) {
                    ForEach(results) { city in
                        Button { model.choose(city) } label: {
                            HStack {
                                Text(city.name).fontWeight(.semibold)
                                Text([city.admin1,city.country].compactMap { $0 }.joined(separator: ", ")).foregroundStyle(Ink.muted)
                                Spacer()
                                Image(systemName: "arrow.up.right")
                            }.lineLimit(1).frame(height: 47).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                        Rectangle().fill(Ink.rule).frame(height: 1)
                    }
                }
                Spacer()
            }
        }.padding(.top,24).onAppear { focused = !demo }
    }
}

struct YearChart: View {
    let chart: Comparison
    let preview: Bool
    let example: String?
    let stale: Bool
    let status: String
    @ObservedObject private var model = WeatherStore.shared
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var hovered: Int?
    @State private var pinned: Int?
    @State private var visible = false
    @FocusState private var typing: Bool
    private var birth: String { preview ? (example == "Birth year" ? String(chart.first + chart.warmest) : "") : model.birth }
    private var marked: Int? { chart.birthIndex(birth) }
    private var pin: Int? { example == "Pinned year" ? chart.coolest : pinned }
    private var chosen: Int? { example == "Cold day" ? 39 : hovered ?? pin ?? marked }
    private let width: CGFloat = 456
    // Keep the plot's footprint fixed. Even at full lift the stripe stays
    // five points inside the plot, clear of both record annotation rows.
    private let plotHeight: CGFloat = 144
    private func center(_ index: Int) -> CGFloat { (CGFloat(index)+0.5)*width/40 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if stale {
                HStack {
                    Image(systemName: "clock")
                    Text("\(chart.date.key(chart.date.year)) · \(status)").lineLimit(1).minimumScaleFactor(0.86)
                    Spacer()
                    if !model.busy {
                        Button("Retry") { Task { await model.load() } }.buttonStyle(.plain).fontWeight(.semibold)
                    }
                }.font(.system(size: 12)).foregroundStyle(Ink.warm).frame(height: 24)
            } else { Spacer().frame(height: 18) }
            HStack(alignment: .lastTextBaseline, spacing: 0) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(Degrees.text(chart.delta,signed:true))
                        .font(.system(size: 48,weight: .medium)).tracking(-1.8)
                        .foregroundStyle(Ink.accent(chart.delta)).lineLimit(1).minimumScaleFactor(0.75)
                    Text(chart.date.label).foregroundStyle(Ink.muted)
                }.frame(width: 166,alignment: .leading)
                metric(chart.forecast, stale ? "Forecast high" : "Today’s high")
                metric(chart.average, chart.present.count == 40 ? "40-year average" : "Mean of \(chart.present.count) highs")
            }.font(.system(size: 13,weight: .medium)).frame(height: 80)
            Spacer(minLength: 4)
            record(chart.warmest, high: true)
            stripes
            record(chart.coolest, high: false)
            axis
            Spacer(minLength: 4)
            Rectangle().fill(Ink.rule).frame(height:1)
            HStack(spacing: 12) {
                detail
                Spacer(minLength: 0)
                HStack(spacing: 9) {
                    Text("Birth year").foregroundStyle(Ink.muted)
                    TextField("YYYY", text: Binding(get: { birth }, set: { text in
                        guard !preview else { return }
                        pinned = nil
                        model.setBirth(text)
                    })).focused($typing).textFieldStyle(.plain).multilineTextAlignment(.center)
                        .font(.system(size: 14, weight: .medium).monospacedDigit())
                        .frame(width: 60,height: 30).overlay(RoundedRectangle(cornerRadius: 6).stroke(typing ? Ink.cold : Ink.rule))
                        .onSubmit { typing = false }
                        .accessibilityLabel("Birth year").help("Highlight a year. Clear to remove.")
                }
            }.font(.system(size: 13)).frame(height: 44).padding(.top,10)
        }
        .onAppear { visible = true }
    }

    private func metric(_ value: Double, _ title: String) -> some View {
        VStack(alignment: .leading,spacing: 6) {
            Text(Degrees.text(value)+"C").font(.system(size: 25,weight: .medium)).tracking(-0.6)
            Text(title).foregroundStyle(Ink.muted)
        }.lineLimit(1).minimumScaleFactor(0.8).frame(maxWidth: .infinity,alignment: .leading)
    }

    private func record(_ i: Int, high: Bool) -> some View {
        let x = center(i)
        let text = (high ? "High  " : "Low  ") + Degrees.text(chart.highs[i]!) + "  ·  " + String(chart.first+i)
        return ZStack(alignment: .topLeading) {
            Text(text).font(.system(size: 12,weight: .semibold)).fixedSize()
                .frame(width: 146,alignment: x < 73 ? .leading : x > width-73 ? .trailing : .center)
                .offset(x: max(0,min(x-73,width-146)),y: high ? 0 : 12)
            ForEach(chart.highs.indices.filter { chart.highs[$0] == chart.highs[i] }, id: \.self) { match in
                Image(systemName: "triangle.fill").font(.system(size: 8))
                    .rotationEffect(.degrees(high ? 180 : 0)).position(x: center(match),y: high ? 21 : 6)
            }
        }.frame(width: width,height: 28,alignment: .topLeading)
            .foregroundStyle(high ? Ink.warm : Ink.cold)
    }

    private var stripes: some View {
        let colors = chart.colors
        let step = width/40
        let animate = !preview && !reduce
        let selection = chosen
        let birthIndex = marked
        return ZStack(alignment: .topLeading) {
            ForEach(0..<40, id: \.self) { i in
                let lifted = selection == i
                let birthday = birthIndex == i
                let inset: CGFloat = lifted ? 5 : 14
                Rectangle().fill(colors[i])
                    .overlay {
                        if birthday {
                            Image(systemName: "diamond.fill").font(.system(size: 7))
                                .foregroundStyle(Ink.black).padding(1).background(.white)
                        } else if chart.highs[i] == nil {
                            Rectangle().fill(Ink.rule).frame(width: 6,height: 2)
                        }
                    }
                    .overlay(Rectangle().strokeBorder(lifted || birthday ? Color.white : .clear, lineWidth: 2))
                    .overlay(Rectangle().strokeBorder(lifted || birthday ? Ink.black : .clear, lineWidth: 0.8))
                    .frame(width: ceil(step*2)/2 + (lifted ? 3 : 0), height: plotHeight - 2*inset)
                    .compositingGroup()
                    .shadow(color: Ink.black.opacity(lifted ? 0.35 : 0), radius: 3, y: 1)
                    .offset(x: lifted ? -1.5 : 0, y: inset)
                    .animation(animate ? .easeInOut(duration: 0.16) : nil, value: lifted)
                    .scaleEffect(y: visible || !animate ? 1 : 0.01,anchor: .bottom)
                    .animation(animate ? .easeOut(duration: 0.42).delay(Double(i)*0.014) : nil, value: visible)
                    .offset(x: (CGFloat(i)*step*2).rounded()/2)
                    .zIndex(lifted ? 1 : 0)
                    .accessibilityLabel(description(i))
            }
        }
        .frame(width: width,height: plotHeight,alignment: .topLeading)
        .padding(.horizontal, 10).clipped().padding(.horizontal, -10)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            if case let .active(p) = phase { hovered = Comparison.stripe(at:p.x,width:width) }
            else { hovered = nil }
        }
        .onTapGesture { point in
            let index = Comparison.stripe(at:point.x,width:width)
            pinned = pinned == index ? nil : index
            typing = false
        }
    }

    private var axis: some View {
        ZStack {
            ForEach([0,10,20,30,39], id: \.self) { i in
                Text(String(chart.first+i)).position(x: min(width-15,max(15,center(i))),y: 11)
            }
        }.font(.system(size: 11,weight: .medium).monospacedDigit()).foregroundStyle(Ink.muted)
            .frame(height: 22)
    }

    private func description(_ i: Int) -> String {
        String(chart.first+i) + "   " + (chart.highs[i].map { Degrees.text($0)+"C" } ??
            (chart.date.exists(in: chart.first+i) ? "No reading" : "No leap day"))
    }

    @ViewBuilder private var detail: some View {
        if let i = chosen {
            VStack(alignment: .leading,spacing: 3) {
                HStack(spacing: 6) {
                    Text(description(i)).fontWeight(.semibold)
                    if i == marked { Image(systemName:"diamond.fill").font(.system(size: 9)) }
                    if pin == i { Image(systemName:"pin.fill").font(.system(size: 11)) }
                }
                if let t = chart.highs[i] {
                    Text(Degrees.text(t-chart.average,signed:true) + " from average").foregroundStyle(Ink.muted)
                }
            }
        } else if birth.count == 4 {
            Text("Choose \(chart.first)–\(chart.date.year-1).").foregroundStyle(Ink.warm)
        } else {
            VStack(alignment: .leading,spacing: 4) {
                HStack(spacing: 6) {
                    Text("Cooler")
                    Ribbon(colors: (0..<11).map { Ink.color(Double($0)/5-1) }).frame(width: 88,height: 9)
                    Text("Warmer")
                }.fontWeight(.medium)
                Text(chart.present.count < 40 ? "Grey marks years without a reading." : "Hover to explore or click to pin a year.")
                    .font(.system(size: 12)).foregroundStyle(Ink.muted)
            }
        }
    }
}
