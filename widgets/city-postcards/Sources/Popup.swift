import SwiftUI
import DockMagicKit

struct PostagePopup: View {
    let c: PopupContext
    @ObservedObject var model = PostOffice.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var searching = false
    @State var flipped = false
    @State var removed: (Card,Int)?
    @State var dragged: Int?
    @State var offset: CGFloat = 0
    @State var target: Int?
    @State var retry = false
    @FocusState var focus: Bool
    var motion: Animation? { reduce ? nil : .spring(response:0.49,dampingFraction:0.82) }
    var deck: Deck { c.isPreview ? Samples.deck(c.previewState,c.previewExample) : model.deck }
    var search: Bool { searching || c.previewExample == "Search" || deck.cards.isEmpty }
    var back: Bool { flipped || c.previewExample == "Forecast" }
    var ready: Bool { c.isPreview || model.ready }
    func failed(_ card:Card) -> Bool { c.isPreview ? c.previewState == .failed : model.failed.contains(card.id) }
    func select(_ id:Int) {
        guard model.deck.selected != id else { return }
        flipped = false
        withAnimation(motion) { model.deck.selected = id }
        model.save()
    }
    func deal() {
        var copy = deck
        copy.step(1)
        if let id = copy.selected { select(id) }
    }
    func flip() { withAnimation(motion) { flipped.toggle() } }
    func add(_ place: Place) {
        model.deck.add(place)
        model.save()
        searching = false
        flipped = false
        removed = nil
        model.query = ""
        Task { await model.fetch(place) }
    }
    func remove(_ id:Int) {
        guard let i = deck.cards.firstIndex(where: { $0.id == id }) else { return }
        removed = (deck.cards[i],i)
        if deck.selected == id { flipped = false }
        model.deck.remove(id)
        model.save()
    }
    func undo() {
        guard let (card,index) = removed else { return }
        if !model.deck.cards.contains(where: { $0.id == card.id }) {
            model.deck.cards.insert(card,at:min(index,deck.cards.count))
            if deck.selected == nil { model.deck.selected = card.id }
            model.save()
            if card.report == nil { Task { await model.fetch(card.place) } }
        }
        removed = nil
    }
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let now = c.isPreview ? Samples.now : tick.date
            VStack(spacing:0) {
                header.frame(height:55)
                if !ready {
                    Spacer()
                    Text(model.storageError ? "Couldn’t open your saved stack." : "Opening your stack…").font(serif(17))
                    if model.storageError { Button("Try again") { Task { await model.refresh() } }.padding() }
                    Spacer()
                } else if search {
                    searchView
                } else if let card = deck.top {
                    stack(card,now).frame(height:269,alignment:.top)
                    controls(card,now).frame(height:37)
                    rows(now)
                }
            }
            .frame(width:386,height:519,alignment:.top)
            .padding(.horizontal,20)
            .foregroundStyle(Color.ivory).buttonStyle(.plain).lineLimit(1)
            .background(LinearGradient(colors:[Color(ink:0x1c4649),Color(ink:0x102d31)],startPoint:.topLeading,endPoint:.bottomTrailing))
        }
        .task {
            if !c.isPreview && !model.ready { await model.refresh() }
            if !model.query.isEmpty { searching = true }
        }
    }
    var header: some View {
        HStack(spacing:9) {
            Image(systemName:"paperplane.fill").font(.system(size:17)).foregroundStyle(Color(ink:0xf9ae72))
            Text("City Postcards").font(serif(21,true))
            Spacer()
            if removed != nil {
                Button("Undo") { undo() }.foregroundStyle(Color.paper).help("Undo removal")
            }
            if ready && !deck.cards.isEmpty {
                Button {
                    searching.toggle()
                    model.query = ""
                } label: {
                    Label(search ? "Done" : "Add city",systemImage:search ? "checkmark" : "plus")
                        .font(.system(size:13,weight:.semibold)).padding(.horizontal,12).frame(height:28)
                        .background(Color.ivory.opacity(0.11),in:Capsule())
                        .overlay(Capsule().stroke(Color.paper.opacity(0.28)))
                }.keyboardShortcut("n",modifiers:.command)
            }
        }
    }
    func stack(_ card:Card,_ now:Date) -> some View {
        let many = deck.cards.count > 1
        return ZStack {
            if deck.cards.count > 2 {
                RoundedRectangle(cornerRadius:5).fill(Color(ink:0xd89163))
                    .padding(.horizontal,6).rotationEffect(.degrees(-2)).offset(y:10)
            }
            if many {
                RoundedRectangle(cornerRadius:5).fill(Color(ink:0xe6cc9e))
                    .rotationEffect(.degrees(1.8)).offset(y:5)
                    .shadow(color:.black.opacity(0.28),radius:3,y:1)
            }
            TurningCard(angle:back ? 180 : 0,c:c,card:card,now:now,failed:failed(card),multiple:many,deal:deal,flip:flip)
                .id(card.id)
                .transition(reduce ? .identity : .asymmetric(
                    insertion:.scale(scale:0.95).combined(with:.offset(y:10)).combined(with:.opacity),
                    removal:.offset(x:-330,y:-15).combined(with:.opacity)))
                .zIndex(1)
        }.frame(width:386,height:248)
    }
    func controls(_ card:Card,_ now:Date) -> some View {
        HStack(spacing:6) {
            if model.storageError {
                Button("Save failed · Retry") { model.save() }
            } else if failed(card) || card.minutes(now) >= 60 {
                Button {
                    Task { await model.fetch(card.place) }
                } label: {
                    Label(card.report == nil ? "Retry" : "Last update \(card.age(now)) · Retry",systemImage:"arrow.clockwise")
                        .foregroundStyle(Color(ink:0xffb483))
                }.disabled(model.loading.contains(card.id))
            } else {
                Text(card.report != nil ? "Updated \(card.age(now))" : "Updating…")
            }
            Button(action:model.source) {
                HStack(spacing:2) {
                    Text(model.linkFailed ? "Link failed" : "Data").underline()
                    Image(systemName:"arrow.up.right").font(.system(size:9,weight:.bold))
                }.frame(height:24)
            }.help("Weather data from open-meteo.com · CC BY 4.0")
            Spacer(minLength:1)
            if deck.cards.count > 1 {
                Button(action:deal) {
                    HStack(spacing:6) {
                        Text("\(deck.index+1) of \(deck.cards.count)").foregroundStyle(Color.muted)
                        Text("Next card")
                        Image(systemName:"arrow.right")
                    }.frame(height:29).foregroundStyle(Color.paper)
                }.keyboardShortcut(.rightArrow,modifiers:[])
            } else {
                Button(back ? "Show skyline" : "Show forecast",action:flip)
            }
        }.font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
    }

    func rows(_ now:Date) -> some View {
        ScrollViewReader { reader in
            ScrollView {
                VStack(spacing:0) {
                    ForEach(deck.cards) { item in
                        row(item,now,reader).id(item.id).zIndex(dragged == item.id ? 5 : 0)
                    }
                }.coordinateSpace(name:"cityList")
            }
            .onChange(of:deck.selected) { _,id in
                if let id { withAnimation(motion) { reader.scrollTo(id) } }
            }
        }.frame(height:150)
    }
    func row(_ item:Card,_ now:Date,_ reader:ScrollViewProxy) -> some View {
        let active = deck.top?.id == item.id
        let dragging = dragged == item.id
        let i = deck.cards.firstIndex { $0.id == item.id } ?? 0
        let start = deck.cards.firstIndex { $0.id == dragged } ?? i
        let end = target ?? start
        let shift:CGFloat = (i > start && i <= end) ? -50 : (i < start && i >= end) ? 50 : 0
        return HStack(spacing:4) {
            Image(systemName:"line.3.horizontal").font(.system(size:12,weight:.bold))
                .foregroundStyle(Color.muted).frame(width:28,height:44).contentShape(Rectangle())
                .help("Drag to reorder").accessibilityLabel("Reorder \(item.place.name)")
                .highPriorityGesture(DragGesture(minimumDistance:3,coordinateSpace:.named("cityList"))
                    .onChanged { value in
                        dragged = item.id
                        offset = value.location.y - value.startLocation.y
                        let next = min(deck.cards.count-1,max(0,i+Int((offset/50).rounded())))
                        if next != target {
                            withAnimation(motion) {
                                target = next
                                reader.scrollTo(deck.cards[next].id)
                            }
                        }
                    }.onEnded { _ in
                        withAnimation(motion) {
                            model.deck.move(item.id,to:target ?? i)
                            target = nil
                            dragged = nil
                            offset = 0
                        }
                        model.save()
                    })
            Button { select(item.id) } label: {
                HStack(spacing:9) {
                    CityPrint(place:item.place,night:item.night(now),sky:item.sky,miniature:true)
                        .frame(width:50,height:30).border(Color.paper,width:1.5)
                    VStack(alignment:.leading,spacing:1) {
                        Text(item.place.name).font(serif(item.place.name.count > 15 ? 12 : 15,true))
                            .minimumScaleFactor(0.8).lineLimit(2).multilineTextAlignment(.leading)
                        if item.place.name.count <= 15 {
                            Text(item.place.country ?? "").font(.system(size:11)).foregroundStyle(Color.muted)
                        }
                    }
                    Spacer(minLength:0)
                    Text(item.place.clock(now)).monospacedDigit().font(.system(size:12,weight:.medium)).foregroundStyle(Color.muted)
                    Image(systemName:failed(item) || item.minutes(now) >= 60 ? "exclamationmark.circle" : item.sky.icon(item.night(now)))
                        .font(.system(size:14)).frame(width:20)
                    Text(item.degrees).font(serif(16,true)).frame(width:39,alignment:.trailing)
                }.frame(height:46).contentShape(Rectangle())
            }.help(item.place.region)
            Button { remove(item.id) } label: {
                Image(systemName:"xmark").font(.system(size:11,weight:.semibold))
                    .foregroundStyle(Color.muted).frame(width:29,height:38).contentShape(Rectangle())
            }.accessibilityLabel("Remove \(item.place.name)").help("Remove \(item.place.name)")
        }.frame(height:48)
        .background(dragging ? Color(ink:0x396466) : Color.white.opacity(active ? 0.11 : 0.025),in:RoundedRectangle(cornerRadius:7))
        .overlay(alignment:.leading) { if active { Capsule().fill(Color(ink:0xffac79)).frame(width:3,height:24) } }
        .padding(.vertical,1)
        .offset(y:dragging ? offset : shift)
    }

    var searchView: some View {
        let demo = c.previewExample == "Search"
        let results = demo ? [Samples.paris,Place(id:4717560,name:"Paris",country:"United States",country_code:"US",admin1:"Texas",latitude:33.66,longitude:-95.56,timezone:"America/Chicago")] : model.results
        return VStack(spacing:10) {
            HStack {
                Image(systemName:"magnifyingglass")
                TextField("Search for a city",text:demo ? .constant("Paris") : $model.query)
                    .textFieldStyle(.plain).font(.system(size:15)).focused($focus)
                    .onSubmit { retry.toggle() }
                if !model.query.isEmpty || demo {
                    Button { model.query = ""; focus = true } label: { Image(systemName:"xmark.circle.fill") }
                        .accessibilityLabel("Clear search")
                }
            }.padding(.horizontal,12).frame(height:39)
            .background(Color.black.opacity(0.19),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).stroke(Color.paper.opacity(0.42)))
            .task(id:model.query+String(retry)) { if !c.isPreview { await model.search(model.query) } }
            .onAppear { focus = true }
            if !demo && model.query.isEmpty {
                Spacer()
                VStack(spacing:0) {
                    CityPrint(place:nil,night:false,sky:.clear)
                        .frame(width:336,height:175)
                        .overlay(alignment:.topLeading) {
                            Text("Greetings!").font(.custom("Georgia-BoldItalic",size:30)).foregroundStyle(Color.navy)
                                .padding(.leading,14).padding(.top,17)
                        }
                    Text(deck.cards.isEmpty ? "Where do your friends live?" : "Where to next?").font(serif(19,true))
                        .foregroundStyle(Color.navy).frame(height:48)
                }.padding(8).background(Color.paper).overlay(Grain()).clipShape(RoundedRectangle(cornerRadius:4))
                .shadow(color:.black.opacity(0.3),radius:5,y:5).rotationEffect(.degrees(-3))
                Spacer()
                Text(deck.cards.isEmpty ? "Search above to add your first postcard." : "Search above to add or remove a city.")
                    .font(serif(15)).padding(.bottom,30)
            } else if results.isEmpty {
                Text(model.searchStatus).foregroundStyle(Color.muted).padding(.top,30)
                if model.searchStatus.contains("unavailable") { Button("Retry") { retry.toggle() } }
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing:4) {
                        ForEach(results) { place in
                            let exists = deck.cards.contains(where: { $0.id == place.id })
                            HStack {
                                VStack(alignment:.leading,spacing:2) {
                                    Text(place.name).font(serif(16,true)).minimumScaleFactor(0.72)
                                    Text(place.region).font(.system(size:12)).minimumScaleFactor(0.8).foregroundStyle(Color.muted)
                                }
                                Spacer()
                                Button { if exists { remove(place.id) } else { add(place) } } label: {
                                    Label(exists ? "Remove" : "Add",systemImage:exists ? "minus" : "plus")
                                        .font(.system(size:12,weight:.bold)).padding(.horizontal,10).frame(height:28)
                                        .background(Color.paper.opacity(0.12),in:Capsule())
                                }
                            }.padding(.horizontal,12).frame(height:52).background(Color.white.opacity(0.055),in:RoundedRectangle(cornerRadius:8))
                        }
                    }
                }
            }
        }.padding(.bottom,10)
    }
}
