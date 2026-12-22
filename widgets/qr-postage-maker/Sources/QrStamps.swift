import DockMagicKit
import SwiftUI

struct QrStamps: DockWidget {
    let id="qr-stamps", name="QR Stamps", symbol="envelope.fill"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.wide}
    var tileChrome:TileChrome {.fullBleed}
    var popupSizing:PopupSizing {
        let s=CGSize(width:580,height:496)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    var previewStates:[PreviewState]{[.empty,.loading]}
    var previewExamples:[String]{["Wi-Fi","Contact"]}
    func tile(_ c:TileContext)->some View { Face(c:c) }
    func popup(_ c:PopupContext)->some View { Desk(c:c) }
}
extension Book {
    static let sample:Book={
        var b=Book()
        b.draft=Issue(ink:.red,first:"example.org")
        b.add()
        b.draft=Issue(kind:.wifi,ink:.green,first:"Reading Room",open:true)
        b.add()
        b.draft=Issue(ink:.blue,first:"https://example.com")
        b.add()
        b.pin=b.items.first?.id
        return b
    }()
}
struct Face:View {
    let c:TileContext
    @ObservedObject var album=Album.shared
    var body:some View {
        let size=min(c.size.height,c.size.width)-4
        let item=c.isPreview ? (c.previewState == .empty || c.previewState == .loading ? nil:Book.sample.pinned):album.book.pinned
        let wide=(c.edge == .bottom && c.size.width-size>74) || (c.edge == .bottom && c.size.width-size>47 && size>=40 && item?.kind == .link)
        let show=c.tier == .full && size>=48
        let ink=item?.ink.color ?? navy
        HStack(spacing:4){
            ZStack {
                Teeth(count:size<40 ? 6:11).fill(paper,style:FillStyle(eoFill:true)).clipped()
                if show,let item,let m=PrintCache.matrix(item) {
                    Code(matrix:m,ink:ink).padding(2)
                } else {
                    Rectangle().fill(ink).padding(size*0.115)
                    Image(systemName:"envelope.fill").font(.system(size:size*0.45)).foregroundStyle(paper)
                }
            }.frame(width:size,height:size)
            if wide {
                VStack(spacing:0){
                    Image(systemName:item?.kind.icon ?? "airplane").font(.system(size:size*0.26))
                    Text(item?.kind.rawValue ?? "Stamps").font(.custom("Georgia-Bold",size:min(13,max(10,size*0.22)))).fixedSize()
                }.foregroundStyle(paper)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .background((c.isPopupOpen ? rust : c.isHovered ? mat : navy).clipShape(RoundedRectangle(cornerRadius:7)))
        .scaleEffect(c.isPressed ? 0.91:1).tileValue(item?.kind.rawValue ?? "Open stamp album")
    }
}

struct Desk:View {
    let c:PopupContext
    @ObservedObject var album=Album.shared
    @State var selected:UUID?
    @State var notice=""

    var loading:Bool { c.isPreview ? c.previewState == .loading : !album.ready }
    var book:Book {
        if !c.isPreview {return album.book}
        if loading || c.previewState == .empty {return Book()}
        var b=Book.sample
        if c.previewExample=="Wi-Fi" {b.draft.kind = .wifi}
        if c.previewExample=="Contact" {b.draft.kind = .contact}
        return b
    }
    var draft:Issue {book.draft}
    var current:Issue? {book.items.first{$0.id==selected} ?? book.items.first}
    func field(_ label:String,_ key:WritableKeyPath<Issue,String>,secure:Bool=false)->some View {
        let binding=Binding(get:{draft[keyPath:key]},set:{v in
            album.book.draft[keyPath:key]=String(v.prefix(1024))
            notice=""
        })
        return Group {
            if secure { SecureField(label,text:binding) }
            else { TextField(label,text:binding) }
        }.textFieldStyle(.plain).padding(.horizontal,10).frame(height:32)
            .background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(navy.opacity(0.28)))
    }
    var hint:String {
        if (draft.payload?.utf8.count ?? 0)>500 {return "Shorten the details to fit the stamp."}
        switch draft.kind {
        case .link:return draft.title.isEmpty || draft.printable ? "Links default to https://":"Enter a valid web address."
        case .wifi:return draft.first.utf8.count>32 ? "Network name exceeds 32 bytes." : "Passwords are stored locally in stamps."
        case .contact:return "Add a phone number or email."
        }
    }
    var editor:some View {
        VStack(alignment:.leading,spacing:9){
            HStack(spacing:3){
                ForEach(Kind.allCases,id:\.self){k in
                    Button {
                        if draft.kind != k {album.book.draft=Issue(kind:k,ink:draft.ink)}
                        notice=""
                    } label:{
                        Label(k.rawValue,systemImage:k.icon).font(.system(size:12,weight:.semibold))
                            .frame(maxWidth:.infinity).frame(height:30)
                            .background(draft.kind==k ? navy:Color.clear,in:RoundedRectangle(cornerRadius:5))
                            .foregroundStyle(draft.kind==k ? paper:navy)
                    }
                }
            }.padding(3).background(navy.opacity(0.09),in:RoundedRectangle(cornerRadius:7))
            switch draft.kind {
            case .link:
                Text("Web address").bold().padding(.top,9)
                field("example.org",\.first)
            case .wifi:
                field("Network name",\.first)
                field("WPA / WPA2 password",\.second,secure:true).disabled(draft.open)
                Toggle("Open network",isOn:Binding(get:{draft.open},set:{v in
                    album.book.draft.open=v
                    if v {album.book.draft.second=""}
                }))
            case .contact:
                field("Full name",\.first)
                field("Phone",\.second)
                field("Email",\.third)
            }
            Text(hint).font(.system(size:12))
            Spacer(minLength:0)
            HStack(spacing:8) {
                Text("Ink").bold()
                ForEach(Ink.allCases,id:\.self){ i in
                    Button {album.book.draft.ink=i} label:{
                        Circle().fill(i.color).frame(width:25,height:25).overlay{
                            if i==draft.ink {Image(systemName:"checkmark").bold().foregroundStyle(paper)}
                        }
                    }.help(i.rawValue).accessibilityLabel(i.rawValue)
                }
                Text(draft.ink.rawValue).font(.custom("Georgia-Italic",size:13))
            }
            Button {
                album.book.add()
                selected=album.book.items.first?.id
                notice=""
            } label:{
                Label("Make stamp",systemImage:"seal.fill").bold().frame(maxWidth:.infinity).frame(height:38)
                    .background(rust,in:RoundedRectangle(cornerRadius:7)).foregroundStyle(paper)
            }.disabled(!draft.printable || loading).keyboardShortcut(.return,modifiers:.command)
        }.disabled(loading)
    }
    func export(_ item:Issue,save:Bool){
        Task {
            guard let data=Stamp.png(item) else{notice="Could not render image";return}
            do {
                if save {try await DM.saveFile(name:"QR Stamp.png",data:data)}
                else {try await DM.copyImage(png:data)}
                notice=save ? "PNG saved":"Image copied"
            } catch {notice=save ? "PNG not saved":"Copy failed"}
        }
    }
    var proof:some View {
        VStack(spacing:9){
            Printed(current,animate:!c.isPreview && selected != nil).id(current?.id)
                .compositingGroup().shadow(color:.black.opacity(0.28),radius:3,y:3)
            if let item=current {
                HStack(spacing:14){
                    Button {export(item,save:false)} label:{Label("Copy",systemImage:"doc.on.doc")}
                    Button {export(item,save:true)} label:{Label("Save PNG",systemImage:"arrow.down.to.line")}
                    Button {album.book.pin=book.pin==item.id ? nil:item.id;notice=""} label:{
                        Image(systemName:book.pin==item.id ? "pin.fill":"pin").frame(width:22,height:22)
                    }.help(book.pin==item.id ? "Unpin from Dock":"Pin to Dock")
                    Button {album.book.remove(item);selected=nil;notice=""} label:{
                        Image(systemName:"trash").frame(width:22,height:22)
                    }.help("Delete stamp")
                }.font(.system(size:12,weight:.semibold))
            } else {Text(loading ? "Opening album…":"Fill in the form to begin").frame(height:22)}
        }.foregroundStyle(paper).frame(width:254,height:306).background(mat,in:RoundedRectangle(cornerRadius:10))
    }
    var body:some View {
        VStack(spacing:12){
            HStack {
                Text("QR Stamps").font(.custom("Georgia-Bold",size:27))
                Spacer()
                if album.error && !c.isPreview {
                    Button(loading ? "Retry opening album":"Retry saving album"){
                        if loading {Task{await album.restore()}} else {album.save()}
                    }.foregroundStyle(rust)
                } else if !notice.isEmpty {Text(notice).bold()}
                else {
                    ForEach(0..<12,id:\.self){i in
                        Rectangle().fill(i%2==0 ? rust:navy).frame(width:8,height:15).rotationEffect(.degrees(25))
                    }
                }
            }.frame(height:32)
            HStack(spacing:18){editor;proof}.frame(height:306)
            Rectangle().fill(navy.opacity(0.25)).frame(height:1)
            HStack {
                Text("Stamp album").font(.custom("Georgia-Bold",size:17))
                Spacer()
                Text("\(book.items.count) of 12  ·  Stored locally").font(.system(size:12))
            }
            if book.items.isEmpty {
                Label(loading ? "Opening your collection…":"Your first stamp will be pinned to the Dock.",systemImage:"book.closed")
                    .frame(maxWidth:.infinity).frame(height:48).background(navy.opacity(0.06),in:RoundedRectangle(cornerRadius:6))
            } else {
                ScrollView(.horizontal,showsIndicators:false){
                    HStack(spacing:8){
                        ForEach(book.items){item in
                            Button {selected=item.id;notice=""} label:{
                                HStack(spacing:6){
                                    Image(systemName:item.kind.icon).frame(width:30,height:34).foregroundStyle(paper)
                                        .background(Teeth(count:6).fill(item.ink.color,style:FillStyle(eoFill:true)).clipped())
                                    Text(item.title).lineLimit(1).truncationMode(.middle)
                                    Spacer(minLength:0)
                                    if book.pin==item.id {Image(systemName:"pin.fill").foregroundStyle(rust)}
                                }.padding(.horizontal,8).frame(width:171,height:48)
                                    .background(navy.opacity(0.06),in:RoundedRectangle(cornerRadius:7))
                                    .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(current?.id==item.id ? rust:.clear,lineWidth:1.5))
                            }.help(item.title)
                        }
                    }
                }.frame(height:48)
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
            .font(.system(size:13)).foregroundStyle(navy).buttonStyle(.plain).background(paper).environment(\.colorScheme,.light)
    }
}
