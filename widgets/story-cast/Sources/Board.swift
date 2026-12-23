import SwiftUI

struct TagPlace: Identifiable {
    let link: ThreadLink
    let point: CGPoint
    let width: CGFloat
    let direction: Double?
    var id: UUID { link.id }
    static func arrange(_ v: Volume) -> [TagPlace] {
        var occupied = v.people.map { CGRect(x:$0.x-61,y:$0.y-77,width:122,height:154) }
        var result = [TagPlace]()
        for link in v.links.reversed() {
            guard let a = v.person(link.from), let b = v.person(link.to) else { continue }
            let direction = link.directional ? atan2(b.y-a.y,b.x-a.x) : nil
            let fullWidth = min(112,CGFloat(link.label.count)*8+(link.directional ? 34 : 22))
            // Try a compact arrow on crowded threads where the full slip won't fit.
            placement: for width in link.directional ? [fullWidth, 24] : [fullWidth] {
                for t in [0.5,0.36,0.64,0.25,0.75,0.42,0.58,0.15,0.85] {
                    let p = CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
                    let box = CGRect(x:p.x-width/2,y:p.y-17,width:width,height:34)
                    if occupied.contains(where: { $0.intersects(box) }) { continue }
                    occupied.append(box)
                    result.append(TagPlace(link:link,point:p,width:width,direction:direction))
                    break placement
                }
            }
        }
        return result
    }
}

struct Board: View {
    let volume: Volume
    let motion: UUID?
    let movingPin: UUID?
    let movingLink: UUID?
    let select: (Person) -> Void
    let edit: (ThreadLink) -> Void
    let move: (UUID,CGPoint) -> Void
    @GestureState private var drag: (UUID, CGSize)?
    @Environment(\.accessibilityReduceMotion) var reduce

    func point(_ p:Person) -> CGPoint {
        guard let (id,delta) = drag, id == p.id else { return p.point }
        return Person.bound(CGPoint(x:p.x+delta.width,y:p.y+delta.height),height:volume.wallHeight)
    }
    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                Seating(event:motion,enabled:true) { progress,slack,lift,drawing in
                    ZStack(alignment:.topLeading) {
                        ForEach(volume.links) { link in
                            if let a = volume.person(link.from), let b = volume.person(link.to) {
                                Cord(a:point(a),b:point(b),color:link.color,clearance:CGSize(width:45,height:59),
                                     progress:movingLink == link.id ? progress : 1,
                                     sag:movingLink == link.id ? 18*slack : 0)
                            }
                        }
                        if drag == nil {
                            ForEach(TagPlace.arrange(volume)) { tag in
                                let tilt = Angle.degrees(tag.point.x > 350 ? 3 : -4)
                                Button { edit(tag.link) } label: {
                                    HStack(spacing:0) {
                                        if tag.width > 24 {
                                            Rectangle().fill(tag.link.color).frame(width:5)
                                            Text(tag.link.label).font(.script(14)).lineLimit(1).minimumScaleFactor(0.78)
                                                .frame(maxWidth:.infinity)
                                        }
                                        if let direction = tag.direction {
                                            Image(systemName:"arrow.right")
                                                .font(.system(size:14,weight:.heavy))
                                                .rotationEffect(.radians(direction-tilt.radians))
                                                .frame(width:20,height:20)
                                                .background(tag.link.color,in:Circle())
                                                .padding(.horizontal,2)
                                        }
                                    }.frame(width:tag.width,height:26)
                                        .foregroundStyle(Color.ink)
                                        .background(Stock().shadow(color:.black.opacity(0.35),radius:2,y:3))
                                }.buttonStyle(.plain)
                                    .rotationEffect(tilt)
                                    .position(tag.point)
                                    .opacity(drawing && tag.id == movingLink ? 0 : 1)
                            }
                        }
                        ForEach(volume.people) { person in
                            let active = drag?.0 == person.id
                            Portrait(person:person,lift:active && !reduce ? 1 : movingPin == person.id ? lift : 0,selected:active)
                                .frame(width:104,height:132)
                                .rotationEffect(.degrees(active ? 0 : Double([ -5,4,-3,3,-4,5 ][(0...5).contains(person.face) ? person.face : 0])))
                                .contentShape(Rectangle())
                                .gesture(DragGesture(minimumDistance:4,coordinateSpace:.named("board"))
                                    .updating($drag) { val,state,_ in state = (person.id,val.translation) }
                                    .onEnded { val in move(person.id,CGPoint(x:person.x+val.translation.width,y:person.y+val.translation.height)) })
                                .onTapGesture { select(person) }
                                .position(point(person)).zIndex(active ? 2 : 1)
                                .accessibilityLabel(person.name).accessibilityAddTraits(.isButton)
                                .id(person.id)
                        }
                    }.frame(width:720,height:volume.wallHeight).coordinateSpace(name:"board")
                }
            }
            .onChange(of:volume.people.count) { old,new in
                if old < new, let id = volume.people.last?.id, id == movingPin {
                    proxy.scrollTo(id,anchor:.center)
                }
            }
        }
    }
}

struct SlipButton: ButtonStyle {
    var shade: Color = .greenInk
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.serif))
            .lineLimit(1).padding(.horizontal,13).frame(minHeight:33)
            .foregroundStyle(Color.paper)
            .background {
                RoundedRectangle(cornerRadius:5).fill(shade.gradient)
                    .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color.brass.opacity(0.5),lineWidth:1).padding(2))
                    .shadow(color:.black.opacity(0.32),radius:1,y:2)
            }.opacity(configuration.isPressed ? 0.68 : 1)
    }
}

struct LedgerField: View {
    let hint: String
    @Binding var value: String
    var multiline = false
    var body: some View {
        TextField("",text:$value,prompt:Text(hint).foregroundColor(Color.ink.opacity(0.64)),axis:multiline ? .vertical : .horizontal)
            .textFieldStyle(.plain).font(.system(size:15,design:.serif))
            .lineLimit(multiline ? 3...6 : 1...1)
            .foregroundStyle(Color.ink).tint(Color.rust)
            .padding(.horizontal,10).padding(.vertical,8)
            .background(Color(0xfff8e5),in:RoundedRectangle(cornerRadius:3))
            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Color(0x916c49),lineWidth:1))
            .accessibilityLabel(hint)
    }
}

struct Sheet<Content:View>: View {
    let title: String
    var width: CGFloat = 462
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            Text(title).font(.book(22)).foregroundStyle(Color.rust)
            Rectangle().fill(Color.rust.opacity(0.5)).frame(height:1)
            content()
        }.font(.system(size:15,design:.serif)).foregroundStyle(Color.ink)
            .buttonStyle(SlipButton()).padding(28).frame(width:width)
            .background {
                Stock().overlay(Rectangle().strokeBorder(Color(0xaa8254),lineWidth:1).padding(7))
                    .shadow(color:.black.opacity(0.55),radius:10,y:9)
            }
            .overlay(alignment:.top) { Tack().frame(width:17,height:17).offset(y:-4) }
            .environment(\.colorScheme,.light)
    }
}
