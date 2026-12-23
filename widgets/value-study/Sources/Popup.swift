import DockMagicKit
import SwiftUI

struct StudioPopup: View {
    let c: PopupContext
    @ObservedObject var model: Studio
    var body: some View {
        let inset = min(c.size.width,c.size.height)/30 + 15
        ZStack(alignment:.top) {
            Easel()
            VStack(spacing:10) {
                HStack(spacing:7) {
                    Text("Value Squint").font(.system(size: c.size.width < 580 ? 23 : 27, weight:.bold,design:.serif))
                    Spacer()
                    if model.study != nil {
                        Button { model.pick() } label: { Label("Open photo",systemImage:"folder") }
                            .keyboardShortcut("o")
                        Button { model.export() } label: { Label("Save PNG",systemImage:"arrow.down.to.line") }
                            .buttonStyle(InkButton(active:true))
                            .keyboardShortcut("s")
                            .disabled(model.study?.settings != model.prefs)
                    }
                }.frame(height:36)
                if let study = model.study {
                    if let status = model.problem ?? model.busy {
                        Text(status).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.rust)
                    }
                    work(study)
                    HStack(spacing:6) {
                        Button { model.adjust { $0.flipped.toggle() } } label: {
                            Label("Flip",systemImage:"arrow.left.and.right")
                        }.buttonStyle(InkButton(active:model.prefs.flipped)).keyboardShortcut("f",modifiers:[])
                        Button { model.original.toggle() } label: {
                            Label("Original",systemImage:"eye")
                        }.buttonStyle(InkButton(active:model.original)).keyboardShortcut("o",modifiers:[])
                        Spacer()
                        Image(systemName:"scope").foregroundStyle(Color.rust)
                        if let point = model.point,
                           let value = study.sample(x:point.x,y:point.y,original:model.original) {
                            Text("Value \(value) of 9").bold()
                            ScaleStrip(count:9).frame(width:90,height:14).overlay {
                                Rectangle().strokeBorder(Color.rust,lineWidth:2).frame(width:10,height:18)
                                    .offset(x:CGFloat(value-5)*10)
                            }
                        } else {
                            Text("Click the image to read a value")
                        }
                    }.font(.system(size:13,design:.serif)).frame(height:32)
                    Rectangle().fill(Color.ink.opacity(0.35)).frame(height:1)
                    Controls(model:model,study:study).frame(height:136)
                        .padding(.bottom,3)
                } else {
                    welcome
                }
            }
            .disabled(model.busy != nil)
            .buttonStyle(InkButton())
            .padding(inset)
            Clip().frame(width:c.size.width < 600 ? 62 : 76).padding(.top,2)
        }
        .foregroundStyle(Color.ink)
        .frame(width:c.size.width,height:c.size.height)
        .onAppear { if !c.isPreview { model.start() } }
    }

    var welcome: some View {
        VStack(spacing:16) {
            Spacer()
            BlankSheet().frame(maxWidth:c.size.width*0.39,maxHeight:c.size.height*0.24)
                .rotationEffect(.degrees(-5))
            Text(model.busy ?? (model.problem == nil ? "Start a value study" : "Photo unavailable"))
                .font(.system(size:25,weight:.bold,design:.serif))
            Text(model.busy != nil ? "Your photo stays on this computer." :
                    model.problem ?? "See the big shapes of light and shade in your photo.")
                .font(.system(size:15,design:.serif))
                .multilineTextAlignment(.center).frame(maxWidth:366)
            if model.busy == nil {
                HStack {
                    if model.retry { Button("Retry") { model.reload() } }
                    Button { model.pick() } label: {
                        Label("Open photo",systemImage:"folder").padding(.vertical,4).padding(.horizontal,8)
                    }.buttonStyle(InkButton(active:true)).keyboardShortcut("o")
                }
            }
            Spacer()
            Text("2 to 5 values   ·   Adjustable squint   ·   PNG export")
                .font(.system(size:13,weight:.medium,design:.serif))
            Text("Works offline. The last study is kept on this computer.")
                .font(.system(size:12)).foregroundStyle(Color.lake)
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
            .overlay(Rectangle().strokeBorder(Color.ink.opacity(0.34),style:StrokeStyle(lineWidth:1,dash:[6,4])))
    }

    func work(_ study: Study) -> some View {
        GeometryReader { proxy in
            let size = proxy.size
            let aspect = CGFloat(study.photo.width)/CGFloat(study.photo.height)
            let w = min(size.width,size.height*aspect), h = min(size.height,size.width/aspect)
            ZStack {
                Color(pigment:0x837e74)
                PrintView(study:study,original:model.original)
                    .frame(width:w,height:h)
                    .overlay {
                        if let p = model.point {
                            Circle().strokeBorder(.white,lineWidth:3)
                                .overlay(Circle().strokeBorder(.black,lineWidth:1.5))
                                .frame(width:16,height:16)
                                .position(x:p.x*w,y:p.y*h)
                        }
                    }
                    .clipped()
                    .contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { d in
                        guard w > 0, h > 0 else { return }
                        model.point = CGPoint(x:min(1,max(0,d.location.x/w)),y:min(1,max(0,d.location.y/h)))
                    })
                    .help("Click or drag to read lightness from 1 (black) to 9 (white)")
            }.frame(width:size.width,height:size.height)
        }
    }
}

struct InkButton: ButtonStyle {
    var active = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:13,weight:.semibold,design:.serif))
            .lineLimit(1).fixedSize()
            .padding(.horizontal,10).frame(minHeight:29)
            .foregroundStyle(active ? Color.paper : Color.ink)
            .background(active ? Color.lake : Color.paper.opacity(0.6),in:RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(active ? Color.lake : Color.ink.opacity(0.6)))
            .brightness(configuration.isPressed ? -0.14 : 0)
            .opacity(enabled ? 1 : 0.57)
    }
}

private struct Controls: View {
    @ObservedObject var model: Studio
    let study: Study
    var body: some View {
        GeometryReader { proxy in
            let a = proxy.size.width
            HStack(alignment:.top,spacing:14) {
                VStack(alignment:.leading,spacing:5) {
                    Text("Values")
                    HStack(spacing:4) {
                        ForEach(2...5,id:\.self) { n in
                            Button { if n != model.prefs.count { model.adjust { $0.select(n) } } } label: {
                                Text("\(n)").font(.system(size:16,weight:.bold,design:.serif))
                                    .frame(maxWidth:.infinity,minHeight:31)
                                    .foregroundStyle(n == model.prefs.count ? Color.paper : .ink)
                                    .background(n == model.prefs.count ? Color.lake : .clear,in:RoundedRectangle(cornerRadius:3))
                                    .overlay(RoundedRectangle(cornerRadius:3).strokeBorder(Color.ink.opacity(0.5)))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain).accessibilityLabel("\(n) values")
                        }
                    }
                    Spacer()
                    HStack {
                        Text("Squint")
                        Spacer()
                        Text("\(model.prefs.blur)%").font(.system(size:12,weight:.medium,design:.monospaced))
                    }
                    SliderLine(value:model.prefs.blur,label:"Squint",tone:false) { percent in
                        model.adjust { $0.squint(percent) }
                    }
                }.frame(width:a*0.292)
                rule
                VStack(alignment:.leading,spacing:3) {
                    HStack {
                        Text("Thresholds")
                        Spacer(minLength:0)
                        Button { model.adjust { $0.select($0.count) } } label: {
                            Image(systemName:"arrow.counterclockwise").frame(width:22,height:22).foregroundStyle(Color.lake)
                        }.buttonStyle(.plain).help("Space thresholds evenly").accessibilityLabel("Space thresholds evenly")
                    }
                    VStack(spacing:0) {
                        ForEach(Array(model.prefs.splits.enumerated()),id:\.offset) { i,cut in
                            HStack(spacing:4) {
                                SliderLine(value:cut,label:"Threshold \(i+1)",tone:true) { new in
                                    model.adjust { $0.move(i,to:new) }
                                }
                                Text("\(cut)%").font(.system(size:12,weight:.medium,design:.monospaced)).frame(width:30,alignment:.trailing)
                            }.frame(maxHeight:.infinity)
                        }
                    }.frame(maxHeight:.infinity)
                }.frame(width:a*0.28)
                rule
                VStack(alignment:.leading,spacing:5) {
                    Text("Area by value")
                    HStack(alignment:.bottom,spacing:3) {
                        let shares = study.shares
                        ForEach(Array(shares.enumerated()),id:\.offset) { i,n in
                            let fill = Color(white:Double(Photo.grey(Double(i)/Double(shares.count-1)))/255)
                            VStack(spacing:4) {
                                Spacer(minLength:0)
                                Text("\(n)%").font(.system(size:11,weight:.bold,design:.serif)).fixedSize()
                                Rectangle().fill(fill).frame(height:CGFloat(n)*65/CGFloat(max(1,shares.max() ?? 100)))
                                    .overlay(Rectangle().strokeBorder(Color.ink.opacity(0.65),lineWidth:n==0 ? 0 : 0.8))
                                Rectangle().fill(fill).frame(height:11).overlay(Rectangle().strokeBorder(Color.ink.opacity(0.6),lineWidth:0.8))
                            }.frame(maxWidth:.infinity)
                        }
                    }
                }
            }.frame(height:proxy.size.height).font(.system(size:15,weight:.bold,design:.serif))
        }
    }
    var rule: some View { Rectangle().fill(Color.ink.opacity(0.25)).frame(width:1) }
}

private struct SliderLine: View {
    let value: Int
    let label: String
    let tone: Bool
    let set: (Int) -> Void
    var body: some View {
        GeometryReader { proxy in
            let w = max(1,proxy.size.width-14)
            let x = w*CGFloat(value)/100
            ZStack(alignment:.leading) {
                Capsule().fill(LinearGradient(colors:tone ? [.black,.white] : [Color.lake,Color.lake.opacity(0.14)],startPoint:.leading,endPoint:.trailing))
                    .overlay(Capsule().strokeBorder(Color.ink.opacity(0.5),lineWidth:0.7))
                    .frame(width:w,height:7).padding(.horizontal,7)
                Circle().fill(Color.rust)
                    .overlay(Circle().strokeBorder(Color.paper,lineWidth:1.6))
                    .frame(width:14,height:14).shadow(color:.black.opacity(0.5),radius:1,y:1)
                    .offset(x:x)
            }.frame(height:proxy.size.height)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { drag in
                    let t = min(1,max(0,(drag.location.x-7)/w))
                    if t.isFinite { set(Int((100*t).rounded())) }
                })
        }.frame(height:26)
        .accessibilityElement()
        .accessibilityLabel(label).accessibilityValue("\(value) percent")
        .accessibilityAdjustableAction { direction in set(value + (direction == .increment ? 1 : -1)) }
    }
}
