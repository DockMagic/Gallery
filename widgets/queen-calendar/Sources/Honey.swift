import SwiftUI

enum Capping {
    static func fraction(_ days: Int, cell: Int) -> Double {
        guard (0..<7).contains(cell) else { return 0 }
        return min(1,max(0,(Double(days)-Double(cell*4))/4))
    }
    static func delay(_ day: Int) -> Double { Double(max(1,min(28,day))-1)*0.04 }
    static func marks(_ day: Int) -> [String] {
        switch day {
        case 8: return ["seal.fill"]
        case 16: return ["crown.fill"]
        case 21...22: return ["heart.fill"]
        case 23...28: return ["heart.fill","oval.portrait.fill"]
        default: return []
        }
    }
}

struct WaxButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .foregroundStyle(primary ? bark : cream)
            .padding(.horizontal,12).frame(minHeight:28)
            .background(Capsule().fill((primary ? wax : caramel).gradient))
            .overlay(Capsule().strokeBorder(wax.opacity(primary ? 0.85 : 0.42)))
            .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.45)
    }
}
struct HoneyPaper: View {
    var body: some View {
        Canvas { ctx, size in
            var grid = Path()
            for row in 0...Int(size.height/30)+1 {
                for col in 0...Int(size.width/35)+1 {
                    let x = CGFloat(col)*35 + CGFloat(row%2)*17.5
                    grid.addPath(Hex().path(in:CGRect(x:x-17.5,y:CGFloat(row)*30.31-20.21,width:35,height:40.42)))
                }
            }
            ctx.stroke(grid,with:.color(wax.opacity(0.065)),lineWidth:0.8)
        }.background(LinearGradient(colors:[Color(red:0.27,green:0.14,blue:0.045),bark],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}

struct WaxCell: View {
    let width: CGFloat
    let fill: Double
    let day: Int
    let today: Bool
    let revealed: Bool
    let moving: Bool
    var body: some View {
        let lit = revealed && fill > 0
        let marks = Capping.marks(day)
        ZStack {
            Hex().fill(bark.opacity(0.8))
            Hex().fill(RadialGradient(colors:[cream,wax,Color(red:0.83,green:0.39,blue:0.035)],center:UnitPoint(x:0.38,y:0.28),startRadius:0,endRadius:width*0.73))
                .mask(alignment:.bottom) { Rectangle().frame(height:width*0.98*fill) }
                .scaleEffect(lit ? 1 : 0.64).opacity(lit ? 1 : 0)
            Hex().stroke(wax.opacity(0.66),lineWidth:width*0.045)
            if !marks.isEmpty {
                HStack(spacing:1) {
                    ForEach(marks,id:\.self) { mark in
                        Image(systemName:mark).font(.system(size:marks.count == 1 ? 12 : 10,weight:.bold))
                    }
                }.foregroundStyle(lit ? bark : wax)
            }
            if today {
                Hex().stroke(bark,lineWidth:4)
                Hex().stroke(Color.white,lineWidth:2)
            }
        }.frame(width:width*0.85,height:width*0.98)
            .animation(moving ? .easeOut(duration:0.12).delay(Capping.delay(day)) : nil,value:lit)
    }
}

struct Comb: View {
    let days: Int
    var strip = false
    var play = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var appeared = false
    var body: some View {
        GeometryReader { g in
            let w = min(g.size.width / (strip ? 14.5 : 3),g.size.height / (strip ? 2.04 : 2.9))
            let moving = play && !reduce
            ZStack {
                ForEach(0..<(strip ? 28 : 7),id:\.self) { i in
                    let row = strip ? i/14 : (i < 2 ? 0 : i < 5 ? 1 : 2)
                    let x = strip ? CGFloat(i%14)-6.75+CGFloat(row)*0.5 : CGFloat(i)-[0.5,3,5.5][row]
                    WaxCell(width:w,fill:strip ? (i < days ? 1 : 0) : Capping.fraction(days,cell:i),
                            day:strip ? i+1 : 0,today:strip && days == i+1,
                            revealed:!moving || appeared,moving:moving)
                        .position(x:g.size.width/2+x*w,y:g.size.height/2+(CGFloat(row)-(strip ? 0.5 : 1))*w*0.87)
                }
            }
        }
        .task(id:reduce) {
            guard play else { return }
            if !reduce {
                do { try await Task.sleep(for:.milliseconds(60)) }
                catch { return }
            }
            appeared = true
        }
        .onDisappear { appeared = false }
    }
}

struct HiveRow: View {
    let hive: Hive
    let today: Int
    let selected: Bool
    var body: some View {
        HStack(spacing:9) {
            Canvas { ctx, _ in
                for i in 0..<28 {
                    let x = CGFloat(i%14)*6 + CGFloat(i/14)*3
                    let r = CGRect(x:x,y:CGFloat(i/14)*5.3,width:5,height:5.8)
                    ctx.fill(Hex().path(in:r),with:.color(i < today-hive.start ? wax : cream.opacity(0.24)))
                }
            }.frame(width:87,height:12)
            Text(hive.clean).fontWeight(.bold).frame(maxWidth:.infinity,alignment:.leading)
            Text(hive.next.map(Hive.title) ?? "All checked").font(.callout).foregroundStyle(cream.opacity(0.86)).layoutPriority(1)
            Text(hive.due.map { Days.remaining($0-today) } ?? "Done").bold().foregroundStyle(wax).frame(width:52,alignment:.trailing)
        }.lineLimit(1).padding(.horizontal,10).frame(height:33)
            .background(RoundedRectangle(cornerRadius:9).fill(selected ? caramel : bark.opacity(0.68)))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(wax.opacity(selected ? 0.85 : 0.18)))
            .contentShape(Rectangle())
    }
}
