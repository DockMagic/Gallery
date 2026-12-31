import DockMagicKit
import SwiftUI

struct Cabinet:View {
    let c:PopupContext
    @ObservedObject var drawer:Drawer
    @State private var expanded:UUID?
    @State private var tearing:UUID?
    @State private var pulled = false
    @State private var settled = false
    @State private var raised = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var motion:Animation? { reduce || c.isPreview ? nil : .easeInOut(duration:0.4) }
    var body:some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                Image(systemName:"globe").font(.system(size:21,weight:.medium)).foregroundStyle(Color.brass)
                Text("Domain Leases").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                if drawer.opened && drawer.book.draft == nil {
                    if drawer.book.leases.contains(where:{ !$0.manual }) {
                        Button(drawer.checking.isEmpty ? "Refresh" : "Checking…") {
                            Task { await drawer.refresh(forced:true) }
                        }.disabled(!drawer.checking.isEmpty).buttonStyle(Press())
                    }
                    Button("Add domain") { drawer.edit(Draft()) }.buttonStyle(Press(brass:true))
                        .keyboardShortcut("n",modifiers:.command)
                }
            }.padding(.horizontal,16).frame(height:58)
            if !drawer.saveError.isEmpty {
                Button(drawer.saveError) { Task { await drawer.flush() } }.buttonStyle(Press(danger:true)).padding(.bottom,5)
            }
            ZStack {
                RoundedRectangle(cornerRadius:8).fill(LinearGradient(colors:[Color(rgb:0x031718),.deep,Color(rgb:0x154246)],startPoint:.top,endPoint:.bottom))
                    .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(.black.opacity(0.55),lineWidth:2))
                HStack {
                    ForEach([0,1],id:\.self) { i in
                        if i == 1 { Spacer() }
                        Bevel(radius:2,metal:true).frame(width:5).padding(.vertical,12)
                    }
                }.padding(.horizontal,5)
                if drawer.book.draft != nil {
                    Editor(drawer:drawer,remove:remove,calendarPreview:c.isPreview && c.previewExample == "Calendar")
                        .transition(reduce ? .identity : .offset(y:96))
                } else if drawer.book.leases.isEmpty {
                    empty
                } else {
                    list.transition(reduce ? .identity : .offset(y:-96))
                }
            }
            .animation(motion,value:drawer.book.draft != nil)
            .clipShape(RoundedRectangle(cornerRadius:9))
            .padding(.horizontal,9)
            .offset(y:pulled || c.isPreview || reduce ? 0 : -72)
            .clipped()
            front.offset(y:pulled || c.isPreview || reduce ? 0 : -72)
        }
        .disabled(drawer.deleting != nil)
        .foregroundStyle(Color.vellum)
        .background(Bevel(radius:12))
        .environment(\.locale,Locale(identifier:"en_US"))
        .onDisappear {
            drawer.lastFiled = nil
            raised = false
            settled = false
            pulled = false
        }
        .task {
            if !c.isPreview { drawer.rollDay(force:true) }
            await Task.yield()
            guard !Task.isCancelled else { return }
            withAnimation(motion) { pulled = true }
            if !reduce && !c.isPreview {
                try? await Task.sleep(for:.milliseconds(400))
            }
            if !Task.isCancelled { settled = true }
        }
    }

    var list:some View {
        ScrollViewReader { proxy in
            ScrollView {
                let files = drawer.book.sorted
                VStack(spacing:10) {
                    ForEach(files) { lease in
                        let first = lease.id == files.first?.id
                        let lifted = first && (raised || reduce || c.isPreview)
                        Deed(lease:lease,today:drawer.today,expanded:expanded == lease.id,
                             lifted:lifted,
                             checking:drawer.checking.contains(lease.id),fresh:drawer.lastFiled == lease.id,
                             tear:tearing == lease.id,expand:{
                                withAnimation(motion) {
                                    expanded = expanded == lease.id ? nil : lease.id
                                    proxy.scrollTo(lease.id,anchor:.top)
                                }
                             },edit:{ drawer.edit(Draft(lease)) })
                            .offset(y:lifted ? -24 : 0)
                            .padding(.top,first ? 24 : 0)
                            .padding(.horizontal,first ? 0 : 4)
                            .zIndex(first ? 1 : 0)
                            .id(lease.id)
                    }
                }.padding(.horizontal,17).padding(.vertical,14)
            }.task(id:settled) {
                guard settled, !reduce, !c.isPreview else { return }
                withAnimation(.easeOut(duration:0.3)) { raised = true }
            }.onAppear {
                if let id = drawer.deleting ?? drawer.lastFiled {
                    proxy.scrollTo(id,anchor:.center)
                }
            }
        }.allowsHitTesting(tearing == nil)
    }
    func remove(_ id:UUID) {
        drawer.deleting = id
        drawer.edit(nil)
        Task { @MainActor in
            if !reduce {
                try? await Task.sleep(for:.milliseconds(430))
                tearing = id
                try? await Task.sleep(for:.milliseconds(410))
            }
            drawer.erase(id)
            drawer.deleting = nil
            drawer.lastFiled = nil
            tearing = nil
        }
    }
    var front:some View {
        let count = drawer.book.leases.count
        let unknown = drawer.book.unsetCosts
        return VStack(spacing:6) {
            HStack(spacing:13) {
                Fastener().frame(width:8,height:8)
                VStack(spacing:2) {
                    Text(drawer.opened ? "\(count) \(count == 1 ? "DEED" : "DEEDS")" : "LEASES")
                        .font(.system(size:11,weight:.bold,design:.monospaced)).tracking(1)
                    Pull().frame(width:84,height:15)
                }
                Spacer()
                HStack {
                    Text(unknown > 0 ? "Yearly · \(unknown) unset" : "Yearly total").font(.system(size:13,weight:.semibold))
                    Spacer()
                    Text(count == 0 ? "—" : Money.display(drawer.book.total(drawer.today)))
                        .font(.system(size:18,weight:.bold,design:.serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.72)
                }.foregroundStyle(Color.ink).padding(.horizontal,13).frame(height:36).background(Paper()).padding(3).background(Bevel(radius:5,metal:true))
                Fastener().frame(width:8,height:8)
            }.padding(.horizontal,18)
            if drawer.opened {
                HStack {
                    Button(drawer.book.muted == true ? "Alerts off" : "Alerts on") { drawer.toggleAlerts() }.buttonStyle(Press())
                    if drawer.alertError.isEmpty {
                        Text("60, 14 and 2 days before expiry · 9 AM local time").font(.system(size:12))
                    } else {
                        Button(drawer.alertError) { drawer.plan() }.buttonStyle(Press(brass:true))
                    }
                }
            }
        }.padding(.vertical,10)
    }

    var empty:some View {
        let error = drawer.readError
        return VStack(spacing:13) {
            FileBox(levels:[],raised:!error,reduce:reduce).frame(width:142,height:127)
            Text(error ? "Drawer unavailable" : drawer.opened ? "File your first deed" : "Opening the drawer")
                .font(.system(size:24,weight:.bold,design:.serif))
            Text(error ? "Saved records couldn’t be read. Writing is paused to keep your files safe." :
                    drawer.opened ? "Look up a .com or .net domain, or enter other endings by hand. Add a client and yearly cost to each deed." : "Reading saved domains and their last registration records.")
                .font(.system(size:14)).multilineTextAlignment(.center).lineSpacing(3).frame(width:286)
            if error {
                Button("Try reading again") { Task { await drawer.open() } }.buttonStyle(Press())
            } else if drawer.opened {
                Button("Add a domain") { drawer.edit(Draft()) }.buttonStyle(Press())
            }
        }.foregroundStyle(Color.ink).frame(width:355,height:346)
            .background(Paper()).padding(8).padding(.top,24)
            .background(Manila().fill(Color.brass.gradient))
    }
}
