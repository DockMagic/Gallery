import SwiftUI
import DockMagicKit

struct Exhibit: View {
    let book: Volume?
    let art: NSImage?
    let preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var out = false
    @State private var angle = 0.0
    var body: some View {
        let cloth = ink(book?.tint ?? 0x236759)
        ZStack {
            RoundedRectangle(cornerRadius:4).fill(cloth)
            RoundedRectangle(cornerRadius:3).fill(cream).padding(3)
            VStack(spacing:10) {
                Image(systemName:"leaf.fill").font(.title)
                Text("Shelf Peek").font(.system(size:16,design:.serif).italic())
            }.foregroundStyle(ink(0x694331))
            ZStack {
                cloth
                if let art {
                    Image(nsImage:art).resizable().scaledToFit().frame(width:128,height:188)
                } else {
                    Rectangle().strokeBorder(gold,lineWidth:1).padding(9)
                    Rectangle().strokeBorder(gold.opacity(0.55),lineWidth:1).padding(12)
                    VStack(spacing:12) {
                        Image(systemName:"moon.stars.fill").font(.system(size:33))
                        if let book {
                            Text(book.title).font(.system(size:14,weight:.bold,design:.serif)).lineLimit(3).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                        }
                        Image(systemName:"sparkle")
                    }.foregroundStyle(gold).padding(17)
                }
                HStack(spacing:0) {
                    LinearGradient(colors:[.black.opacity(0.4),.white.opacity(0.16),.black.opacity(0.25),.clear],startPoint:.leading,endPoint:.trailing).frame(width:10)
                    Spacer()
                }
            }.clipShape(RoundedRectangle(cornerRadius:4))
            .rotation3DEffect(.degrees(angle),axis:(x:0,y:1,z:0),anchor:.leading,perspective:0.25)
        }.frame(width:128,height:188)
        .shadow(color:.black.opacity(0.5),radius:6,x:4,y:5)
        .scaleEffect(out || preview || reduced ? 1 : 0.76,anchor:.bottom)
        .offset(x:out || preview || reduced ? 0 : -25)
        .task {
            guard !preview,!reduced else {return}
            withAnimation(.easeOut(duration:0.38)) {out = true}
            guard book != nil else {return}
            do {
                try await Task.sleep(for:.milliseconds(350))
                withAnimation(.easeInOut(duration:0.52)) {angle = -83}
                try await Task.sleep(for:.milliseconds(900))
                withAnimation(.easeInOut(duration:0.6)) {angle = 0}
            } catch {}
        }
    }
}

struct ShelfPeekPopup: View {
    let c: PopupContext
    @ObservedObject var m = Library.shared
    @State private var shelf = false
    let sample = Volume(id:"/works/OL1W",title:"The Moonstone",author:"Wilkie Collins",year:1868,cover:1)
    var listing: Bool { c.isPreview ? ["Want to read","Empty shelf"].contains(c.previewExample ?? "") : shelf }
    var books: [Volume] {
        if !c.isPreview {return m.state.saved}
        return c.previewExample == "Want to read" ? [sample,Volume(id:"2",title:"The Secret Garden",author:"Frances Hodgson Burnett",year:1911,cover:2,tint:0xa04735)] : []
    }
    var busy: Bool { c.isPreview ? c.previewState == .loading : m.busy || !m.ready }
    var book: Volume? {
        if !c.isPreview {return m.state.last}
        return busy || c.previewState == .empty || c.previewState == .failed ? nil : sample
    }
    var note:String {c.isPreview ? (c.previewState == .failed ? "Couldn’t load a book. Check your connection and retry." : "") : m.message}
    var topic:String {c.isPreview ? "Mystery" : m.state.topic}
    func pick(_ subject:String) {Task {await m.pick(subject)}}
    func toggle(_ b:Volume) {
        m.state.toggle(b)
        Task {await m.persist()}
    }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Image(systemName:"books.vertical.fill").foregroundStyle(gold)
                Text("Shelf Peek").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Button {shelf.toggle()} label:{
                    Label(listing ? "Discover" : "Want to read (\(books.count))",systemImage:listing ? "arrow.left" : "bookmark.fill")
                        .padding(.horizontal,12).frame(height:32).background(.white.opacity(0.09),in:Capsule())
                }.foregroundStyle(gold)
            }
            if listing { savedList } else {
                HStack {
                    Text("Subject").foregroundStyle(gold)
                    Menu {
                        ForEach(["Mystery","Science","Gardening","Fantasy","History","Poetry","Romance","Travel","Astronomy","Adventure"],id:\.self) { t in
                            Button(t) {pick(t)}
                        }
                    } label: { HStack { Text(topic); Spacer(); Image(systemName:"chevron.down").font(.system(size:12)) }.padding(.horizontal,10).frame(width:145,height:34).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:8)) }.menuIndicator(.hidden)
                    Spacer()
                    Button {pick(topic)} label:{
                        Label(busy ? "Searching" : book == nil ? "Find a book" : "Shuffle",systemImage:busy ? "hourglass" : "shuffle")
                            .fontWeight(.bold).frame(width:132,height:34).background(gold,in:RoundedRectangle(cornerRadius:8)).foregroundStyle(ink(0x352015))
                    }.keyboardShortcut("r",modifiers:.command)
                }.disabled(busy)
                HStack(spacing:18) {
                    Exhibit(book:book,art:c.isPreview ? nil : m.image,preview:c.isPreview)
                        .id(book?.id).frame(width:156).padding(.bottom,10).frame(maxHeight:.infinity,alignment:.bottom)
                    details.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,12).frame(maxHeight:.infinity)
                .background(LinearGradient(colors:[ink(0x22140f),ink(0x4e2c1d)],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:8))
                .overlay(alignment:.bottom){Plank().frame(height:10)}
            }
            if !note.isEmpty {
                Text(note).font(.system(size:12)).foregroundStyle(gold).lineLimit(2)
            }
        }.font(.system(size:14,weight:.medium)).buttonStyle(.plain).foregroundStyle(cream)
        .padding(18).frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[ink(0x593323),ink(0x341e16),ink(0x40251b)],startPoint:.topLeading,endPoint:.bottomTrailing))
        .task {if !c.isPreview {await m.restore()}}
    }
    @ViewBuilder var details: some View {
        VStack(alignment:.leading,spacing:10) {
            if busy || book == nil {
                Text(busy ? "Searching the shelves" : "What catches your eye?").font(.system(size:24,weight:.bold,design:.serif))
                Text(busy ? "Looking for a book with a cover, author and year." : "Choose a subject or start with Mystery for a surprise.").foregroundStyle(cream.opacity(0.82))
            } else if let b = book {
                let saved = books.contains {$0.id == b.id}
                Text(b.title).font(.system(size:25,weight:.bold,design:.serif)).lineLimit(2).minimumScaleFactor(0.74).help(b.title)
                Text(b.author).lineLimit(1).help(b.author)
                Text("First published in \(String(b.year))").foregroundStyle(gold).font(.system(size:13))
                Button {toggle(b)} label:{
                    Label(saved ? "Saved to shelf" : "Want to read",systemImage:saved ? "bookmark.fill":"bookmark")
                        .frame(width:165,height:34).background(ink(0x266255),in:RoundedRectangle(cornerRadius:8))
                }.help(saved ? "Remove from shelf" : "Save to shelf")
                Button {m.open(b)} label:{Label("Open book page",systemImage:"arrow.up.right.square").frame(height:25)}
            }
        }
    }
    @ViewBuilder var savedList: some View {
        if books.isEmpty {
            VStack(spacing:12) {
                Image(systemName:"books.vertical").font(.largeTitle).foregroundStyle(gold)
                Text("Your shelf is empty").font(.system(size:22,design:.serif))
                Text("Choose Want to read on a book to keep it here.")
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        } else {
            ScrollView {
                LazyVStack(spacing:10) {
                    ForEach(books) { b in
                        HStack(spacing:12) {
                            Binding(color:ink(b.tint),hero:true).frame(width:24,height:58)
                            Button {m.open(b)} label:{
                                VStack(alignment:.leading,spacing:5) {
                                    Text(b.title).font(.system(size:17,weight:.bold,design:.serif))
                                    Text(b.author+" · "+String(b.year)).foregroundStyle(gold)
                                }.frame(maxWidth:.infinity,alignment:.leading)
                            }
                            Button {m.open(b)} label:{Image(systemName:"arrow.up.right.square").frame(width:28,height:32)}.help("Open book page")
                            Button {toggle(b)} label:{Image(systemName:"bookmark.slash").frame(width:28,height:32)}.help("Remove from shelf")
                        }.padding(10).background(.black.opacity(0.2),in:RoundedRectangle(cornerRadius:8))
                    }
                }.padding(.trailing,8)
            }
        }
    }
}
