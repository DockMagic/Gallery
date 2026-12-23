import SwiftUI

struct BrassButton: ButtonStyle {
    var primary = false
    var danger = false
    var inset: CGFloat = 11
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let fill = danger ? Ink.coral : Ink.gold
        let shape = RoundedRectangle(cornerRadius:8,style:.continuous)
        configuration.label.font(.system(size:12,weight:.semibold))
            .foregroundStyle(primary ? Ink.deep : danger ? Ink.coral : Ink.pale)
            .padding(.horizontal,inset).frame(minHeight:30)
            .background {
                shape.fill(LinearGradient(colors:primary ? [Ink.pale,fill,fill.opacity(0.88)] : [Ink.blue,Ink.deep],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.35),radius:2,y:2)
                    .overlay(shape.strokeBorder(fill.opacity(primary ? 0.9 : 0.48),lineWidth:0.8))
            }
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.61 : enabled ? 1 : 0.48)
    }
}

struct Chart: View {
    let reading: Reading
    let selected: UUID?
    var select: (UUID) -> Void

    static let capacity = 5
    var watches: [Watch] { reading.book.watches }
    var page: Int { (watches.firstIndex { $0.id == selected } ?? 0) / Self.capacity }
    var stars: [Watch] { Array(watches.dropFirst(page*Self.capacity).prefix(Self.capacity)) }

    func spot(_ i: Int) -> CGPoint {
        let points: [CGPoint]
        switch stars.count {
        case 1: points = [CGPoint(x:301,y:86)]
        case 2: points = [CGPoint(x:190,y:116),CGPoint(x:386,y:64)]
        case 3: points = [CGPoint(x:143,y:98),CGPoint(x:283,y:51),CGPoint(x:422,y:118)]
        default: points = [CGPoint(x:123,y:60),CGPoint(x:271,y:43),CGPoint(x:431,y:80),CGPoint(x:349,y:146),CGPoint(x:185,y:143)]
        }
        return points.indices.contains(i) ? points[i] : .zero
    }

    var body: some View {
        ZStack {
            Firmament(large:true)
            if watches.isEmpty {
                LinearGradient(colors:[.clear,Ink.deep.opacity(0.82),Ink.deep.opacity(0.66)],startPoint:.leading,endPoint:.trailing)
            }
            Sweep(tick:reading.sweep)
            if watches.isEmpty {
                invitation
            } else {
                Telescope().frame(width:91,height:91).position(x:55,y:161)
                links
                ForEach(Array(stars.enumerated()),id:\.element.id) { i, watch in
                    let here = spot(i)
                    let focus = watch.id == selected
                    Button { select(watch.id) } label: {
                        VStack(spacing:16) {
                            Star(matched:watch.matches,radius:20,selected:focus,previewPhase:i == 0 ? reading.flarePreview : nil)
                            HStack(spacing:5) {
                                Text(watch.target.kind.rawValue).font(.system(size:10,weight:.bold,design:.monospaced))
                                    .foregroundStyle(watch.matches ? Ink.gold : Ink.ice)
                                Text(watch.target.host).lineLimit(1).truncationMode(.middle)
                                    .font(.system(size:12,weight:focus ? .bold : .medium))
                                    .foregroundStyle(focus ? Ink.pale : .white)
                            }
                            .padding(.horizontal,7).frame(height:21)
                            .background(Ink.deep.opacity(0.92),in:Capsule())
                            .overlay(Capsule().strokeBorder(focus ? Ink.gold.opacity(0.65) : Ink.ice.opacity(0.23),lineWidth:0.8))
                            .frame(maxWidth:138)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain).position(x:here.x,y:here.y+18.5)
                    .accessibilityLabel("\(watch.target.host) \(watch.target.kind.rawValue), \(watch.status)")
                    .help(watch.target.host+" · "+watch.status)
                }
            }
        }
        .frame(width:528,height:216)
        .clipShape(RoundedRectangle(cornerRadius:13))
        .overlay(RoundedRectangle(cornerRadius:13).strokeBorder(Ink.gold.opacity(0.51),lineWidth:1))
    }

    var links: some View {
        Canvas { g,_ in
            let count = stars.count
            guard count > 1 else { return }
            for i in 1...(count == 5 ? count : count-1) {
                let from = spot(i-1), to = spot(i%count)
                let angle = atan2(to.y-from.y,to.x-from.x)*180/CGFloat.pi
                var edge = Path()
                edge.move(to:polar(from,23,Double(angle)))
                edge.addLine(to:polar(to,23,Double(angle)))
                g.stroke(edge,with:.color(Ink.ice.opacity(0.65)),style:StrokeStyle(lineWidth:1.3,dash:[3,3]))
            }
        }.allowsHitTesting(false)
    }

    var invitation: some View {
        HStack(spacing:20) {
            Telescope().frame(width:145,height:145)
            VStack(alignment:.leading,spacing:8) {
                Text(reading.loading ? "Loading your chart" : reading.readError ? "Chart unavailable" : "Watch your first record")
                    .font(.system(size:22,weight:.medium,design:.serif)).foregroundStyle(Ink.pale)
                Text(reading.loading ? "Reading saved records and their answers." : reading.readError ? "Your saved records are untouched." : "Each DNS record gets a star. When the answer matches, its rays open and shine gold.")
                    .font(.system(size:14)).lineSpacing(3).foregroundStyle(.white)
                    .fixedSize(horizontal:false,vertical:true)
            }.frame(width:260,alignment:.leading)
        }.padding(.top,10)
    }
}
