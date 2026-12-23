import SwiftUI

struct Rack: View {
    @ObservedObject var model: Studio
    @Binding var pages: [Stage:Int]
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var moving: UUID?
    @State private var shift = CGSize.zero
    @State private var target: Stage?
    @State private var flying: UUID?
    let step = 78.0
    struct Slot: Identifiable {
        let job: Job
        let place: Int
        var id:UUID { job.id }
    }
    func row(_ stage:Stage) -> [Job] { model.book.jobs.filter{$0.stage == stage} }
    func page(_ stage:Stage) -> Int {
        min(pages[stage] ?? 0,max(0,row(stage).count-1)/3)
    }
    var slots:[Slot] {
        Stage.allCases.flatMap { stage in
            row(stage).dropFirst(page(stage)*3).prefix(3).enumerated().map { Slot(job:$0.element,place:$0.offset) }
        }
    }
    func label(_ stage:Stage) -> some View {
        let total = row(stage).count
        let start = page(stage)*3
        let remaining = total-min(3,total-start)
        let content = Group {
            VStack(alignment:.leading,spacing:4) {
                Text(stage.name).foregroundStyle(Color.linen).font(.system(size:15,weight:.semibold,design:.serif))
                if remaining > 0 {
                    Text("Page \(page(stage)+1)  +\(remaining) ›").font(.system(size:11,weight:.bold)).foregroundStyle(Color.brass)
                } else if model.phase == .ready {
                    Text("\(total) \(total == 1 ? "job" : "jobs")").font(.system(size:11,weight:.medium)).foregroundStyle(Color(0xc4d3bd))
                }
            }.frame(width:79,height:55,alignment:.leading).contentShape(Rectangle())
        }
        return Group {
            if total > 3 {
                Button { pages[stage] = (page(stage)+1)%((total+2)/3) } label: { content }.buttonStyle(.plain)
            } else { content }
        }
    }
    func destination(_ point:CGPoint) -> Stage? {
        guard point.x >= 0, point.x <= 412, point.y >= 0, point.y < 468 else { return nil }
        return Stage.allCases[Int(point.y/step)]
    }
    func gesture(_ slot:Slot) -> some Gesture {
        DragGesture(minimumDistance:3,coordinateSpace:.named("rack")).onChanged { value in
            moving = slot.id
            let x = 146+Double(slot.place)*102
            let y = 35+Double(slot.job.stage.index)*step
            shift = CGSize(width:max(47-x,min(365-x,value.translation.width)),height:max(35-y,min(430-y,value.translation.height)))
            target = destination(value.location)
        }.onEnded { value in
            model.selected = slot.id
            flying = slot.id
            withAnimation(reduce ? nil : .easeInOut(duration:0.42)) {
                if let stage = destination(value.location), stage != slot.job.stage {
                    var job = slot.job
                    job.stage = stage
                    pages[stage] = row(stage).count/3
                    model.change { book in
                        book.jobs.removeAll{$0.id == job.id}
                        book.jobs.append(job)
                    }
                }
                moving = nil
                target = nil
                shift = .zero
            }
        }
    }
    func easel(_ slot:Slot) -> some View {
        let job = slot.job
        let chosen = model.current?.id == job.id
        let dragging = moving == job.id
        let sz = job.paintingSize(72,50)
        return VStack(spacing:1) {
            Portrait(variant:job.variant,progress:job.stage.fill)
                .frame(width:sz.width,height:sz.height)
                .shadow(color:.black.opacity(0.44),radius:2,x:2,y:2)
                .frame(height:50,alignment:.bottom)
            HStack(spacing:3) {
                if job.stage != .done && job.due <= model.today { Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(Color.rust) }
                ClientName(job.client)
                if job.balance > 0 { Text("$").foregroundStyle(Color.rust) }
            }
            .font(.system(size:11,weight:.bold)).foregroundStyle(Color.ink)
            .padding(.horizontal,5).frame(minWidth:52,maxWidth:94,minHeight:16)
            .background(RoundedRectangle(cornerRadius:2).fill(chosen ? Color.brass : Color(0xecd5ac)))
        }
        .frame(width:96,height:68)
        .background(RoundedRectangle(cornerRadius:6).fill(Color.brass.opacity(chosen ? 0.15 : 0)))
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color.brass.opacity(chosen ? 0.85 : 0),lineWidth:1.5))
        .contentShape(Rectangle()).onTapGesture { model.selected=job.id }
        .gesture(gesture(slot))
        .accessibilityLabel("\(job.client), \(job.stage.name), \(job.due.label)")
        .offset(x:98+Double(slot.place)*102+(dragging ? shift.width : 0),
                y:1+step*Double(job.stage.index)+(dragging ? shift.height : 0))
        .zIndex(dragging ? 10 : chosen ? 6 : flying == job.id ? 2 : 1)
    }
    var body: some View {
        ZStack(alignment:.topLeading) {
            HStack {
                ForEach(0..<2,id:\.self) { index in
                    if index == 1 { Spacer() }
                    RoundedRectangle(cornerRadius:3).fill(.linearGradient(colors:[Color(0x6a3c24),Color(0xb47a4b),Color(0x80502d),Color(0x442718)],startPoint:.leading,endPoint:.trailing))
                        .frame(width:8,height:465)
                        .shadow(color:.black.opacity(0.45),radius:3,x:2,y:2)
                }
            }.frame(width:410)
            ForEach(Stage.allCases) { stage in
                ZStack(alignment:.bottom) {
                    Rectangle().fill(LinearGradient(colors:[.black.opacity(0.22),.clear,.black.opacity(0.08)],startPoint:.top,endPoint:.bottom))
                    if stage == target { Rectangle().fill(Color.brass.opacity(0.2)) }
                    HStack {
                        label(stage)
                        Spacer()
                        if stage == .enquiry && model.book.jobs.isEmpty {
                            Brushes().frame(width:60,height:54).padding(.trailing,16)
                        }
                    }.padding(.horizontal,16).padding(.bottom,11)
                    Rail().frame(height:9)
                }.frame(width:412,height:step).offset(y:step*Double(stage.index))
            }
            ForEach(slots) { slot in easel(slot) }
        }
        .frame(width:412,height:468,alignment:.topLeading)
        .coordinateSpace(name:"rack")
    }
}
