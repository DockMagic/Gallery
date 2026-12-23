import DockMagicKit
import SwiftUI

struct PanelKey: ButtonStyle {
    var lit = false
    func makeBody(configuration c: Configuration) -> some View {
        c.label.font(type(12)).foregroundStyle(lit ? ink : .white)
            .padding(.horizontal,9).frame(minHeight:28)
            .background(LinearGradient(colors:lit ? [Color(red:1,green:0.85,blue:0.52),amber] : [Color(red:0.34,green:0.4,blue:0.45),Color(red:0.20,green:0.24,blue:0.28)], startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:5))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(.white.opacity(0.25),lineWidth:1))
            .shadow(color:.black.opacity(0.85),radius:0.8,y:c.isPressed ? 0 : 2)
            .opacity(c.isPressed ? 0.7 : 1)
            .offset(y:c.isPressed ? 1 : 0)
            .contentShape(Rectangle())
    }
}

struct PrintedLines: Layout {
    func positions(_ width: CGFloat, _ views: Subviews) -> ([CGPoint],CGFloat) {
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        var points = [CGPoint]()
        for v in views {
            let s = v.sizeThatFits(ProposedViewSize(width:width,height:nil))
            if x > 0 && x + s.width > width { x = 0; y += row + 4; row = 0 }
            points.append(CGPoint(x:x,y:y))
            row = max(row,s.height)
            x += s.width + 3
        }
        return (points,y+row)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = max(1,proposal.width ?? 430)
        return CGSize(width:width,height:positions(width,subviews).1)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v,p) in zip(subviews,positions(bounds.width,subviews).0) {
            v.place(at:CGPoint(x:p.x+bounds.minX,y:p.y+bounds.minY),anchor:.topLeading,proposal:.init(width:bounds.width,height:nil))
        }
    }
}

struct StudyDesk: View {
    let c: PopupContext
    @ObservedObject private var model = StripModel.shared
    @State private var focus: Int?
    @State private var revealed = false
    @State private var confirming = false
    var scene: Display { c.isPreview ? Display.preview(c.previewState,c.previewExample) : model.display }
    var rack: Rack { scene.rack }
    var code: String { rack.selected }
    var report: Report? { rack.reports[code] }
    var status: Condition { scene.status(code) }
    var identity: String { code + (report?.raw ?? status.rawValue) }
    var quiz: Bool { rack.quiz }
    var body: some View {
        VStack(spacing:10) {
            HStack(spacing:9) {
                Screw().frame(width:11,height:11)
                Image(systemName:"airplane").font(.system(size:20)).foregroundStyle(amber)
                Text("Metar Strip").font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                if report != nil {
                    Button {
                        model.display.rack.quiz.toggle()
                        revealed = false
                        model.save()
                    } label: {
                        HStack(spacing:6) {
                            Circle().fill(quiz ? ink : Color(white:0.65)).frame(width:7,height:7)
                            Text(quiz ? "Quiz on" : "Quiz")
                        }
                    }.buttonStyle(PanelKey(lit:quiz))
                }
                if !code.isEmpty || status == .unreadable {
                    Button { Task { await model.refresh(manual:true) } } label: {
                        Label(status == .unreadable ? "Retry" : "Refresh",systemImage:"arrow.clockwise")
                    }
                }
                Screw().frame(width:11,height:11)
            }.frame(height:34)
            controls
            Holder(identity:identity,surface:.popup(c),lip:9) {
                if let r = report {
                    reportSheet(r)
                } else {
                    guide
                }
            }
            if let r = report {
                explanation(r)
            } else {
                reference
            }
            HStack(spacing:10) {
                Stripes().frame(width:42,height:10)
                Text("For study only. Not for flight planning.").font(type(12)).foregroundStyle(stock)
                Stripes().frame(width:42,height:10)
            }.frame(height:19)
        }
        .padding(16)
        .foregroundStyle(.white)
        .buttonStyle(PanelKey())
        .background {
            LinearGradient(colors:[Color(red:0.21,green:0.26,blue:0.3),Color(red:0.095,green:0.132,blue:0.16),Color(red:0.14,green:0.18,blue:0.21)],startPoint:.topLeading,endPoint:.bottomTrailing)
            RoundedRectangle(cornerRadius:16).strokeBorder(.white.opacity(0.2),lineWidth:1.5)
        }
        .onChange(of:identity) { _,_ in focus = nil; revealed = false; confirming = false }
        .task { if !c.isPreview { await model.start() } }
    }

    @ViewBuilder var controls: some View {
        if !rack.codes.isEmpty {
            HStack(spacing:6) {
                ForEach(rack.codes,id:\.self) { airport in
                    Button {
                        model.display.rack.selected = airport
                        model.notice = ""
                        confirming = false
                        model.save()
                    } label: {
                        HStack(spacing:4) {
                            if airport == rack.home { Image(systemName:"house.fill").font(.system(size:11)) }
                            Text(airport).font(type(14))
                        }.frame(maxWidth:.infinity)
                    }.buttonStyle(PanelKey(lit:code == airport))
                }
            }
        }
        if status != .unreadable && (status != .loading || !code.isEmpty) {
            HStack(spacing:8) {
                if confirming {
                    Text("Remove \(code) and its report?").font(type(12))
                    Spacer()
                    Button("Cancel") { confirming = false }
                    Button("Remove") { confirming = false; model.remove() }.buttonStyle(PanelKey(lit:true))
                } else {
                    if rack.codes.count < Rack.capacity {
                        TextField("",text:Binding(get:{rack.draft},set:{model.edit($0)}))
                            .environment(\.colorScheme,.light)
                            .overlay(alignment:.leading) {
                                if rack.draft.isEmpty {
                                    Text("ICAO code").font(type(14)).foregroundStyle(ink.opacity(0.74)).allowsHitTesting(false)
                                }
                            }
                            .textFieldStyle(.plain).font(type(14)).foregroundStyle(ink).tint(ink)
                            .padding(.horizontal,9).frame(width:112,height:29)
                            .background(stock,in:RoundedRectangle(cornerRadius:3))
                            .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(.black.opacity(0.55),lineWidth:1.5))
                            .onSubmit { model.add() }.accessibilityLabel("Airport ICAO code")
                        Button("Add airport") { model.add() }.buttonStyle(PanelKey(lit:code.isEmpty))
                    } else { Text("5 airports saved").font(type(12)) }
                    Spacer()
                    if !code.isEmpty {
                        if code != rack.home {
                            Button("Set home") { model.display.rack.home = code; model.save() }
                        } else { Text("Home airport").font(type(12)).foregroundStyle(amber) }
                        Button("Remove") { confirming = true }
                    } else { Text("Up to 5 airports").font(type(12)).foregroundStyle(stock) }
                }
            }.frame(height:30)
        }
        if model.writeFailed {
            HStack {
                Text("Changes haven’t been saved.").font(type(12))
                Button("Retry save") { model.save() }
            }
        } else if !model.notice.isEmpty {
            Text(model.notice).font(type(12)).foregroundStyle(amber)
        }
    }

    func reportSheet(_ r: Report) -> some View {
        let tokens = r.groups
        let selected = chosen(tokens)
        return VStack(spacing:0) {
            HStack(spacing:0) {
                Stripes().frame(width:10)
                Text(code).font(type(26,.heavy)).padding(.horizontal,11)
                rule
                VStack(alignment:.leading,spacing:2) {
                    Text(r.stamp).font(type(12))
                    ObservationTime(report:r,previewDate:scene.previewDate,showsAge:true) { now in
                        let old = scene.old(code, at: now)
                        let tag = status != .ready ? (status == .failed ? "Failed" : status.rawValue) + " · Saved" : old ? "Old" : ""
                        Text((tag.isEmpty ? "" : tag + " · ") + r.age(now))
                            .font(type(11)).foregroundStyle(old ? Color(red:0.62,green:0.18,blue:0.04) : ink.opacity(0.78))
                    }
                }.padding(.leading,10)
                Spacer(minLength:2)
                Text(r.category?.rawValue ?? "Unknown").font(type(r.category == nil ? 14 : 24,.heavy))
                    .foregroundStyle(.white).frame(width:100).frame(maxHeight:.infinity)
                    .background(r.category?.paint ?? ink)
            }.frame(height:46)
            horizontal
            GeometryReader { slot in
                ScrollViewReader { proxy in
                    ScrollView {
                        PrintedLines {
                            ForEach(tokens.indices,id:\.self) { i in
                                Button {
                                    focus = i
                                    revealed = false
                                } label: {
                                    Text(tokens[i]).font(type(19,.semibold)).foregroundStyle(ink)
                                        .multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                                        .padding(.horizontal,3).frame(minHeight:30)
                                        .background(i == selected ? amber : Color.clear,in:RoundedRectangle(cornerRadius:3))
                                        .contentShape(Rectangle())
                                }.buttonStyle(.plain).id(i)
                            }
                        }
                        .padding(.horizontal,12).padding(.vertical,6)
                        .frame(minHeight:slot.size.height, alignment:.center)
                    }
                    .id(identity)
                    .onChange(of:selected) { _,i in proxy.scrollTo(i) }
                }
            }
            horizontal
            if quiz {
                Text("Choose a group, then reveal the answer below.").font(type(12)).frame(height:31)
            } else {
            HStack(spacing:8) {
                Text("CEILING").font(type(11)).opacity(0.76)
                Text(r.ceilingLabel).font(type(14))
                Spacer()
                rule
                Spacer()
                Text("VISIBILITY").font(type(11)).opacity(0.76)
                Text(r.visibility?.label ?? "Unknown").font(type(14))
            }.padding(.horizontal,16).frame(height:31)
            }
        }
    }
    var rule: some View { Rectangle().fill(ink.opacity(0.42)).frame(width:1) }
    var horizontal: some View { Rectangle().fill(ink.opacity(0.46)).frame(height:1) }
    func chosen(_ tokens: [String]) -> Int {
        if let focus, tokens.indices.contains(focus) { return focus }
        return tokens.firstIndex { $0.hasPrefix("BKN") || $0.hasPrefix("VV") || $0.hasSuffix("KT") && quiz } ?? tokens.firstIndex(where:{$0.hasSuffix("KT")}) ?? 0
    }

    func explanation(_ r: Report) -> some View {
        let tokens = r.groups
        let position = chosen(tokens)
        let token = tokens.indices.contains(position) ? tokens[position] : ""
        let remark = tokens.prefix(position).contains("RMK")
        return Holder(identity:identity + String(position),surface:.popup(c),lip:7,paper:bluePaper) {
            VStack(spacing:0) {
                HStack {
                    Text(quiz ? "QUIZ" : "TAP ANY GROUP").font(type(11)).tracking(1)
                    Spacer()
                    Text("Group \(position+1) of \(tokens.count)").font(type(11))
                    Button { focus = (position+tokens.count-1) % max(1,tokens.count); revealed = false } label: {
                        Image(systemName:"chevron.left").frame(width:24,height:23)
                    }.accessibilityLabel("Previous group")
                    Button { focus = (position+1) % max(1,tokens.count); revealed = false } label: {
                        Image(systemName:"chevron.right").frame(width:24,height:23)
                    }.accessibilityLabel("Next group")
                }.buttonStyle(.plain).padding(.horizontal,12).frame(height:31)
                horizontal
                HStack(spacing:0) {
                    ScrollView(.horizontal,showsIndicators:false) {
                        Text(token).font(type(16,.heavy)).frame(minWidth:116)
                    }.frame(width:116).padding(.horizontal,6)
                    rule
                    if quiz && !revealed {
                        HStack {
                            Text("What does this group mean?").font(.system(size:14,weight:.medium))
                            Spacer()
                            Button("Reveal") { revealed = true }.buttonStyle(PanelKey(lit:true))
                        }.padding(.horizontal,12)
                    } else {
                        let answer = Reader.meaning(token,station:code,remark:remark)
                        ViewThatFits(in:.vertical) {
                            Text(answer).fixedSize(horizontal:false,vertical:true)
                            ScrollView { Text(answer).fixedSize(horizontal:false,vertical:true) }
                        }.font(.system(size:15,weight:.medium)).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,12)
                    }
                }
            }
        }.frame(height:116)
    }

    var guide: some View {
        VStack(spacing:0) {
            HStack(spacing:10) {
                Stripes().frame(width:10)
                Image(systemName:"airplane").font(.system(size:22))
                Text("METAR").font(type(20,.heavy))
                Spacer()
                Text(code.isEmpty ? "STATION SETUP" : code).font(type(16)).padding(.trailing,14)
            }.frame(height:43)
            horizontal
            VStack(alignment:.leading,spacing:9) {
                Text(status.title).font(type(20))
                Text(status.guidance).font(.system(size:15,weight:.medium)).fixedSize(horizontal:false,vertical:true)
            }.padding(.horizontal,20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
        }
    }

    var reference: some View {
        Holder(identity:"key",surface:.popup(c),lip:7,paper:bluePaper) {
            VStack(spacing:0) {
                Text("FLIGHT CATEGORIES  /  READ TOP TO BOTTOM").font(type(12)).tracking(0.6).frame(height:30)
                ForEach(Category.allCases.reversed(),id:\.rawValue) { category in
                    horizontal
                    HStack(spacing:12) {
                        Text(category.rawValue).font(type(14,.heavy)).foregroundStyle(.white).frame(width:80,height:26).background(category.paint)
                        Text(category.rule).font(.system(size:14,weight:.medium))
                        Spacer()
                    }
                }
            }
        }.frame(height:152)
    }
}
