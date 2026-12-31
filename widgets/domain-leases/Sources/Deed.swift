import SwiftUI

struct Press:ButtonStyle {
    var brass = false
    var paper = false
    var danger = false
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:12,weight:.semibold)).lineLimit(1)
            .padding(.horizontal,10).frame(minHeight:28)
            .foregroundStyle(danger ? Color.white : brass || paper ? Color.ink : Color.vellum)
            .background {
                if danger { RoundedRectangle(cornerRadius:6).fill(Term.urgent.tint.gradient) }
                else if paper {
                    RoundedRectangle(cornerRadius:5).fill(Color.brass.opacity(0.24))
                        .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(Color.brownInk.opacity(0.42)))
                } else { Bevel(radius:6,metal:brass) }
            }
            .brightness(configuration.isPressed ? -0.13 : 0)
    }
}

struct Rip:Shape {
    let right:Bool
    func path(in rect:CGRect) -> Path {
        var path = Path()
        let side = right ? rect.maxX : rect.minX
        path.move(to:CGPoint(x:side,y:0))
        for i in 0...36 {
            let jitter = (i*29 % 11)-5
            path.addLine(to:CGPoint(x:rect.midX + CGFloat(jitter), y:rect.height*CGFloat(i)/36))
        }
        path.addLine(to:CGPoint(x:side,y:rect.height))
        path.closeSubpath()
        return path
    }
}

struct Deed: View {
    let lease:Lease
    let today:Day
    let expanded:Bool
    let lifted:Bool
    let checking:Bool
    let fresh:Bool
    let tear:Bool
    let expand:()->Void
    let edit:()->Void
    @State private var spread:CGFloat = 1
    @State private var split = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var n:Int { today.until(lease.record.expires) }
    var level:Term { Term.level(n) }
    var body:some View {
        ZStack {
            if tear && !reduce {
                ForEach([false,true],id:\.self) { right in
                    sheet.mask(Rip(right:right))
                        .rotationEffect(.degrees(split ? (right ? 8 : -8) : 0))
                        .offset(x:split ? (right ? 64 : -64) : 0)
                }
            } else { sheet }
        }
        .onChange(of:tear) { _,now in
            if now && !reduce { withAnimation(.easeInOut(duration:0.4)) { split = true } }
        }
        .task(id:fresh) {
            guard fresh && !reduce else { return }
            spread = 0.01
            try? await Task.sleep(for:.milliseconds(350))
            withAnimation(.easeOut(duration:0.3)) { spread = 1 }
        }
    }
    var sheet:some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:6) {
                Text(lease.record.expires.label.uppercased()).tracking(0.6).font(.system(size:11,weight:.heavy,design:.monospaced))
                    .foregroundStyle(Color.ink).padding(.leading,13)
                Spacer()
                if checking { Text("Checking…") }
                else if let issue = lease.issue { Text(issue).foregroundStyle(Color(rgb:0xFFCE8B)) }
                Text(lease.record.checked.map { "Checked " + Day.age($0,today:today) } ?? "Filed by hand")
            }.font(.system(size:11,weight:.medium)).foregroundStyle(Color.vellum).padding(.trailing,6).frame(height:23)
            VStack(spacing:8) {
                HStack(spacing:12) {
                    Wax(level:level,spread:spread).frame(width:42,height:42).padding(.bottom,12)
                    VStack(alignment:.leading,spacing:4) {
                        Text(lease.name).font(.system(size:19,weight:.bold,design:.serif))
                            .lineLimit(expanded ? nil : 1).truncationMode(.middle).fixedSize(horizontal:false,vertical:true)
                        Text(lease.client.isEmpty ? "No client" : lease.client).font(.system(size:13,weight:.medium))
                            .foregroundStyle(Color.brownInk).lineLimit(expanded ? nil : 1).truncationMode(.middle)
                    }
                    Spacer(minLength:0)
                    VStack(alignment:.trailing,spacing:5) {
                        Text(Term.remaining(n)).font(.system(size:15,weight:.bold)).foregroundStyle(level.printColor)
                        Text(lease.cents.map(Money.display) ?? "Cost unset").font(.system(size:13,weight:.semibold))
                    }.monospacedDigit().fixedSize()
                }.contentShape(Rectangle()).onTapGesture(perform:expand)
                if expanded {
                    line("Registrar",lease.record.registrar)
                    line("Created",lease.record.created?.label ?? "")
                    line("Expires",lease.record.expires.label + (lease.manual ? "" : " UTC"))
                    line("Status",lease.record.status)
                    line("Nameservers",lease.record.servers)
                    if let checked = lease.record.checked {
                        line("Checked",Day(checked).label)
                    }
                }
                HStack(spacing:8) {
                    Button(action:expand) {
                        HStack(spacing:5) {
                            Image(systemName:expanded ? "chevron.up" : "chevron.down")
                            Text(expanded ? "Close record" : "View record")
                        }.font(.system(size:12,weight:.bold)).foregroundStyle(Color.enamel).frame(height:22)
                    }.buttonStyle(.plain)
                    Rectangle().fill(Color.brownInk.opacity(0.32)).frame(height:1)
                    Button("Edit deed",action:edit).buttonStyle(Press(paper:true))
                }
            }.padding(.horizontal,15).padding(.vertical,10).background(Paper()).padding(5)
        }.foregroundStyle(Color.ink)
        .background(Manila().fill(LinearGradient(colors:[Color(rgb:0xF9CF88),Color(rgb:0xBB7631)],startPoint:.top,endPoint:.bottom))
            .shadow(color:.black.opacity(lifted ? 0.92 : 0.7),radius:lifted ? 7 : 3,y:lifted ? 12 : 3))
    }
    func line(_ title:String,_ text:String) -> some View {
        HStack(alignment:.top) {
            Text(title).fontWeight(.semibold).foregroundStyle(Color.brownInk).frame(width:92,alignment:.leading)
            Text(text.isEmpty ? "Not listed" : text).textSelection(.enabled).fixedSize(horizontal:false,vertical:true)
            Spacer(minLength:0)
        }.font(.system(size:13))
    }
}
