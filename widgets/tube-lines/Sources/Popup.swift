import SwiftUI
import DockMagicKit

struct SignButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold))
            .foregroundStyle(Color.ink)
            .padding(.horizontal,9).frame(height:29)
            .background(Porcelain(radius:4).brightness(configuration.isPressed ? -0.16 : 0))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color.ink.opacity(0.19)))
            .opacity(enabled ? 1 : 0.45)
            .contentShape(Rectangle())
    }
}

struct TubePopup: View {
    let c: PopupContext
    @ObservedObject var service = Service.shared
    @State private var editing = false
    private var b: Board { c.isPreview ? .example(c.previewState,c.previewExample) : service.board }
    private var choosing: Bool { editing || b.picking || b.empty }
    var body: some View {
        VStack(spacing:0) {
            header
            Color.amber.frame(height:3)
            if choosing {
                chooser
            } else {
                statusList
            }
            footer
        }
        .frame(width:c.size.width,height:c.size.height)
        .background(Wall(height:34))
        .buttonStyle(SignButton())
        .foregroundStyle(Color.ink)
        .task { if !c.isPreview { await service.opened() } }
        .task(id:b.now) {
            if !c.isPreview { await service.waitForAgeChange() }
        }
    }

    private var subtitle: String {
        if choosing { return "Tick lines in commute order" }
        if b.issue == .read { return "Saved lines unavailable" }
        if let report = b.trip.report {
            return "Updated \(report.london)  ·  London"
        }
        return b.issue == nil ? "Checking service" : "No saved report"
    }
    private var header: some View {
        HStack(spacing:10) {
            Train().frame(width:38,height:38)
            VStack(alignment:.leading,spacing:2) {
                Text("Tube Lines").font(.system(size:23,weight:.bold))
                Text(subtitle).font(.system(size:12,weight:.medium))
                    .foregroundStyle(Color(pigment:0xDCEAF4))
            }
            Spacer(minLength:2)
            if b.ready && !b.empty {
                Button(choosing ? "Done" : "Edit lines") { editing = !choosing }
            }
            Stud()
        }.padding(.horizontal,16).frame(height:66).foregroundStyle(.white).background(Rail())
    }

    private var chooser: some View {
        VStack(spacing:1) {
            ForEach(Route.all) { line in
                let index = b.trip.order.firstIndex(of:line.id)
                Button {
                    editing = true
                    service.toggle(line)
                } label: {
                    HStack(spacing:9) {
                        Stripe(line:line,broken:index != nil && b.trip.report?.lines[line.id]?.first?.broken == true,
                               event:b.breaks[line.id]).frame(width:56,height:12)
                        Text(line.name).font(.system(size:14,weight:.semibold))
                        Spacer()
                        if let index {
                            Text("Line \(index + 1)").font(.system(size:11,weight:.semibold)).foregroundStyle(Color.steel)
                        }
                        RoundedRectangle(cornerRadius:4)
                            .fill(index == nil ? Color.white : Color.ink)
                            .frame(width:19,height:19)
                            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color.steel,lineWidth:1.5))
                            .overlay {
                                if index != nil { Image(systemName:"checkmark").font(.system(size:12,weight:.heavy)).foregroundStyle(.white) }
                            }
                    }.padding(.leading,5).padding(.trailing,14)
                        .frame(maxHeight:.infinity).background(Porcelain(radius:3))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityValue(index == nil ? "Not selected" : "Selected")
            }
        }.padding(.horizontal,14).padding(.vertical,9)
    }

    private var statusList: some View {
        ScrollView {
            VStack(spacing:8) {
                HStack {
                    Text("MY COMMUTE").tracking(1.3)
                    Spacer()
                    if b.trip.order.count > 1 { Text("Use arrows to reorder") }
                }.font(.system(size:11,weight:.bold)).foregroundStyle(Color.steel)
                    .padding(.horizontal,9).frame(height:24).background(Porcelain(radius:3))
                if b.issue != nil || !b.hasData {
                    message
                }
                ForEach(b.trip.routes) { line in
                    lineRow(line)
                }
            }.padding(.horizontal,14).padding(.vertical,10)
        }.frame(maxHeight:.infinity)
    }

    private var message: some View {
        HStack(spacing:11) {
            Train().frame(width:32,height:32)
            VStack(alignment:.leading,spacing:4) {
                let title = b.issue?.rawValue ?? "Checking your lines"
                Text(b.hasData ? "\(title) · \(b.age)" : title)
                    .font(.system(size:16,weight:.bold)).foregroundStyle(Color.amber)
                Text(b.hasData ? "Showing the last saved service report." :
                        b.issue?.explanation ?? "Waiting for the latest service report.")
                    .font(.system(size:13)).fixedSize(horizontal:false,vertical:true)
            }
            Spacer(minLength:0)
        }.padding(14).frame(minHeight:b.hasData ? 64:100)
            .foregroundStyle(.white).background(Rail().clipShape(RoundedRectangle(cornerRadius:5)))
    }
    private func lineRow(_ line: Route) -> some View {
        let notices = b.trip.report?.lines[line.id] ?? []
        let broken = notices.first?.broken == true
        return VStack(alignment:.leading,spacing:7) {
            HStack(spacing:7) {
                Stripe(line:line,broken:broken,event:b.breaks[line.id]).frame(width:70,height:17)
                VStack(alignment:.leading,spacing:3) {
                    Text(line.name).font(.system(size:17,weight:.bold))
                    if let main = notices.first {
                        HStack(spacing:4) {
                            if broken { Image(systemName:"exclamationmark.triangle.fill") }
                            Text(main.status)
                        }.font(.system(size:13,weight:.semibold)).foregroundStyle(broken ? Color.fault : .steel)
                    } else {
                        Text(b.issue == nil ? "Checking" : "No report").font(.system(size:13)).foregroundStyle(Color.steel)
                    }
                }.fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
                if b.trip.order.count > 1 {
                    move(line,true)
                    move(line,false)
                }
            }
            ForEach(notices.indices,id:\.self) { i in
                let notice = notices[i]
                if i != 0 { Text(notice.status).font(.system(size:13,weight:.bold)).foregroundStyle(notice.broken ? Color.fault : .steel) }
                if let reason = notice.reason {
                    Text(reason).font(.system(size:13)).lineSpacing(2)
                        .fixedSize(horizontal:false,vertical:true)
                        .padding(.horizontal,8).padding(.vertical,3)
                        .overlay(alignment:.leading) { Rectangle().fill(Color.amber).frame(width:3) }
                }
            }
        }.padding(.leading,5).padding(.trailing,12).padding(.vertical,11)
            .background(Porcelain())
    }
    private func move(_ line: Route, _ up: Bool) -> some View {
        Button { service.move(line,up:up) } label: {
            Image(systemName:up ? "arrow.up" : "arrow.down")
        }.disabled(line.id == (up ? b.trip.order.first : b.trip.order.last))
            .accessibilityLabel("Move \(line.name) \(up ? "up" : "down")")
    }
    private var footer: some View {
        HStack(spacing:8) {
            Stud()
            if b.saveFailed {
                Text("Changes not saved")
                Spacer()
                Button("Save again") { service.save() }
            } else if let (id,_) = b.removed, let line = Route.find(id) {
                Text("\(line.name) removed")
                Spacer()
                Button("Undo") { service.undo() }
            } else {
                Text("Powered by TfL Open Data")
                Spacer()
            }
            if !choosing {
                Button {
                    Task { await service.refresh() }
                } label: {
                    Label(b.busy ? "Checking" : b.issue == nil ? "Refresh" : "Retry",systemImage:"arrow.clockwise")
                }.disabled(b.busy)
            }
            Stud()
        }.padding(.horizontal,15).frame(height:46)
            .font(.system(size:12,weight:.medium)).foregroundStyle(.white)
            .background(Rail())
    }
}
