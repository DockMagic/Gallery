import SwiftUI
import DockMagicKit

struct Key:ButtonStyle {
    @Environment(\.isEnabled) var enabled
    var primary = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .foregroundStyle(primary ? deep : cream)
            .padding(.horizontal,11).frame(height:32)
            .background(RoundedRectangle(cornerRadius:9).fill(primary ? gold.gradient : sea.gradient)
                .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(cream.opacity(0.3)))
                .shadow(color:deep,radius:1,y:2))
            .opacity(enabled ? 1 : 0.55)
            .brightness(configuration.isPressed ? -0.15 : 0)
    }
}
extension View {
    func well() -> some View {
        self.padding(.horizontal,10).frame(height:34)
            .background(deep.opacity(0.8),in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(mint.opacity(0.35)))
    }
}
struct Wheel:View {
    var title:String
    var years:[Int]
    @Binding var year:Int
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var picking = false
    var body:some View {
        let index = years.firstIndex(of:year) ?? -1
        VStack(spacing:5) {
            Text(title).font(.system(size:12,weight:.bold)).foregroundStyle(mint)
            ZStack {
                RoundedRectangle(cornerRadius:12).fill(LinearGradient(colors:[.brown,cream,.white,cream,.brown],startPoint:.top,endPoint:.bottom))
                Rectangle().fill(gold.opacity(0.65)).frame(height:32)
                if index >= 0 {
                    ForEach(Array(years.enumerated()),id:\.element) { i,y in
                        Text(String(y)).font(.system(size:i == index ? 24 : 16,weight:.heavy,design:.rounded))
                            .foregroundStyle(deep.opacity(i == index ? 1 : 0.55))
                            .offset(y:CGFloat(i-index)*32)
                    }.animation(reduce ? nil : .easeInOut(duration:0.3),value:index)
                } else { Text(year == 0 ? "—" : "Missing").foregroundStyle(deep) }
                VStack(spacing:0) {
                    ForEach(-1...1,id:\.self) { step in
                        Button {
                            if step == 0 || index < 0 { picking = !years.isEmpty }
                            else if years.indices.contains(index+step) { year = years[index+step] }
                        } label:{
                            HStack {
                                Spacer()
                                if !years.isEmpty && (step == 0 || (index >= 0 && years.indices.contains(index+step))) {
                                    Image(systemName:step == 0 ? "chevron.down.circle.fill" : step < 0 ? "chevron.up" : "chevron.down").foregroundStyle(deep)
                                }
                            }.padding(.trailing,7).frame(height:32).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(step == 0 ? "Pick year" : step < 0 ? "Previous year" : "Next year")
                    }
                }
            }.frame(width:124,height:96).clipShape(RoundedRectangle(cornerRadius:12))
            .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(gold.opacity(0.75),lineWidth:2))
            .gesture(DragGesture(minimumDistance:8).onEnded { drag in
                let next = index + (drag.translation.height < 0 ? 1 : -1)
                if years.indices.contains(next) { year = years[next] }
            })
            .popover(isPresented:$picking) {
                ScrollView {
                    LazyVGrid(columns:Array(repeating:GridItem(.fixed(65)),count:3)) {
                        ForEach(years.reversed(),id:\.self) { y in
                            Button(String(y)) { year = y; picking = false }.buttonStyle(Key(primary:y == year))
                        }
                    }.padding()
                }.frame(width:246,height:245).background(Housing())
            }
        }
    }
}
struct Console:View {
    let c:PopupContext
    @ObservedObject var m = Machine.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var countries = false
    @State private var search = ""
    @State private var deleting:UUID?
    var book:Ledger { c.isPreview ? Ledger.preview(c.previewState,example:c.previewExample) : m.book }
    func field<T>(_ key:WritableKeyPath<Trip,T>) -> Binding<T> {
        Binding(get:{book.draft[keyPath:key]},set:{m.book.draft[keyPath:key] = $0})
    }
    var countryPicker:some View {
        VStack {
            TextField("Search countries",text:$search).well()
            ScrollView {
                LazyVStack(alignment:.leading) {
                    ForEach(IndexBook.countries.filter { search.isEmpty || IndexBook.name($0).localizedCaseInsensitiveContains(search) },id:\.self) { code in
                        Button {
                            m.book.select(code)
                            countries = false
                            if m.book.cache[code] == nil { m.fetch(code) }
                        } label: { Text(IndexBook.name(code)).frame(maxWidth:.infinity,alignment:.leading) }
                    }
                }
            }
        }.padding().frame(width:300,height:330).background(Housing()).foregroundStyle(cream).buttonStyle(Key())
    }
    var body:some View {
        let b = book, t = b.draft
        let result = t.result(b.prices)
        let loading = c.isPreview ? c.previewState == .loading : m.busy.contains(t.country)
        let offline = c.isPreview ? c.previewState == .failed : m.failed.contains(t.country)
        let noSeries = !t.country.isEmpty && !loading && !offline && (b.prices.isEmpty || m.unavailable.contains(t.country))
        VStack(spacing:8) {
            HStack {
                Text("Price Time Machine").font(.system(size:23,weight:.bold,design:.rounded))
                Spacer()
                Button("New") { m.book.draft = Trip(); deleting = nil }.disabled(t.country.isEmpty && t.amount.isEmpty && t.title.isEmpty)
            }
            HStack {
                Button { search = ""; countries = true } label:{
                    HStack { Text(t.country.isEmpty ? "Pick a country" : IndexBook.name(t.country)).lineLimit(1); Spacer(); Image(systemName:"chevron.down") }
                }.popover(isPresented:$countries) { countryPicker }
                TextField("Local amount",text:field(\.amount)).well().frame(width:153)
                Button(offline ? "Retry" : "Refresh") { m.fetch(t.country) }.disabled(t.country.isEmpty || loading)
            }
            ScrollView {
                Text(loading ? "Loading annual prices…" : t.country.isEmpty ? "Choose a country to see available years." : (offline ? "Offline · " : "") + (b.years.isEmpty ? (offline ? "No local data. Check your connection or access." : "No consumer price data for "+IndexBook.name(t.country)+".") : (noSeries ? "No new series · Cached years · " : "Available years · ")+IndexBook.ranges(b.years)))
                    .frame(maxWidth:.infinity,alignment:.leading)
            }.frame(height:22).foregroundStyle(mint)
            HStack {
                Wheel(title:"START YEAR",years:b.years,year:field(\.from))
                Spacer()
                MarketBasket(count:result?.groceries ?? 0).frame(width:208,height:208)
                Spacer()
                Wheel(title:"TARGET YEAR",years:b.years,year:field(\.to))
            }
            HStack(spacing:12) {
                if let r = result {
                    VStack(alignment:.leading,spacing:5) {
                        Text("Equivalent in "+String(t.to))
                        ScrollView(.horizontal) { Text(IndexBook.money(r.value)).fixedSize() }.frame(height:31).foregroundStyle(gold).font(.system(size:25,weight:.bold)).lineLimit(1).minimumScaleFactor(0.6)
                    }.frame(maxWidth:.infinity,alignment:.leading)
                    metric("Buying power",IndexBook.percent(r.power))
                    metric("Inflation / year",r.annual.map(IndexBook.percent) ?? "Same year")
                } else {
                    VStack(spacing:6) {
                        Text(loading ? "Retrieving price indexes" : offline && b.prices.isEmpty ? "Couldn’t load prices" : t.country.isEmpty ? "What would the same basket cost?" : b.prices.isEmpty ? "Choose another country" : !b.years.contains(t.from) || !b.years.contains(t.to) ? "Select two available years" : "Enter a positive amount up to 1 quadrillion").font(.headline).foregroundStyle(gold)
                        Text("Use local units and a decimal point for cents.")
                    }.frame(maxWidth:.infinity)
                }
            }.padding(.horizontal,13).frame(height:72).background(deep.opacity(0.8),in:RoundedRectangle(cornerRadius:12))
            Text("Buying power tracks your original amount. Inflation compounds forward.\nConsumer prices cover a general basket, not house prices alone.")
                .foregroundStyle(mint).frame(maxWidth:.infinity,alignment:.leading)
            HStack {
                TextField("Comparison name (optional)",text:field(\.title)).well()
                Button(b.saved.contains(where:{$0.id == t.id}) ? "Update" : "Save") { m.book.save() }.buttonStyle(Key(primary:true)).disabled(result == nil)
            }
            HStack {
                Text("Saved comparisons · "+String(b.saved.count)).bold()
                Spacer()
                if !m.warning.isEmpty {
                    Text(m.warning).foregroundStyle(gold)
                    Button("Retry") { if m.ready { m.persist() } else { Task { await m.load() } } }
                }
            }
            ScrollView {
                if b.saved.isEmpty { Text("Save a comparison to revisit it here.").foregroundStyle(mint).padding(.top,8) }
                LazyVStack {
                    ForEach(b.saved) { item in
                        HStack {
                            Text(item.label).lineLimit(1)
                            Spacer()
                            if deleting == item.id {
                                Button("Cancel") { deleting = nil }
                                Button("Confirm delete") { m.book.remove(item.id); deleting = nil }
                            } else {
                                Text(String(item.from)+" → "+String(item.to)).foregroundStyle(mint)
                                Button("Open & edit") { m.book.draft = item }
                                Button("Delete") { deleting = item.id }
                            }
                        }
                    }
                }
            }.frame(maxHeight:.infinity)
        }.padding(18).font(.system(size:12)).monospacedDigit().foregroundStyle(cream)
        .buttonStyle(Key()).textFieldStyle(.plain).environment(\.colorScheme,.dark)
        .background(Housing())
        .disabled(!c.isPreview && !m.ready)
        .overlay {
            if !c.isPreview && !m.ready {
                VStack {
                    MarketBasket(count:0).frame(width:150,height:150)
                    Text(m.warning.isEmpty ? "Opening comparisons" : m.warning).foregroundStyle(cream)
                    if !m.warning.isEmpty { Button("Retry") { Task { await m.load() } }.buttonStyle(Key()) }
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Housing())
            }
        }.task { if !c.isPreview { await m.load() } }
    }
    func metric(_ title:String,_ text:String) -> some View {
        VStack(spacing:6) {
            Text(title)
            Text(text).font(.system(size:17,weight:.bold)).foregroundStyle(mint).lineLimit(1).minimumScaleFactor(0.65)
        }.frame(width:98)
    }
}
