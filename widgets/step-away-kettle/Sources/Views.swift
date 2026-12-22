import SwiftUI
import DockMagicKit

extension Brew {
    func art(_ now:Date,_ t:Double)->PrintBlock {
        PrintBlock(time:t,fill:1-Double(left(now))/Double(duration),green:tea.green)
    }
}
struct TeaTile:View {
    let c:TileContext
    @ObservedObject var m=Teapot.shared
    var body:some View {
        let b=c.isPreview ? Brew.sample(c.previewState,c.previewExample):m.brew
        let w=c.size.width,h=c.size.height
        let stack=c.edge != .bottom || w/h<1.58
        let tiny=h<29 && stack
        TimelineView(.periodic(from:.now,by:b.end == nil || c.isPreview ? 3600:1)){ tick in
            let now=c.isPreview ? Date(timeIntervalSince1970:0):tick.date
            let left=b.left(now)
            let value=left==0 ? "Ready":Tea.clock(left)
            let width=stack ? w:w*0.60
            let font=min(h*(stack ? 0.42:0.48),(width-6)/(value.count==5 ? 2.75:2.16))
            let label=Text(value).font(.system(size:max(10,font),weight:.bold,design:.rounded)).monospacedDigit()
                .foregroundStyle(left==0 ? seal:ink).lineLimit(1).minimumScaleFactor(0.88)
            let layout=stack ? AnyLayout(VStackLayout(spacing:0)):AnyLayout(HStackLayout(spacing:0))
            layout {
                if !tiny {
                    Group {
                        if b.end != nil && left>0 && c.dockVisible {
                            DMAnimation(c,fps:8){t in b.art(now,t)}
                        } else {b.art(now,0)}
                    }.frame(width:stack ? w-6:w-width-3,height:stack ? h-font*1.25-6:h-6)
                }
                VStack(spacing:0){
                    if !stack && h>=48 {
                        Text(b.end == nil ? "Steep":left==0 ? "Pour":"Left")
                            .font(.system(size:11,weight:.bold,design:.serif)).foregroundStyle(sea)
                    }
                    label
                }.frame(width:width-6)
            }.frame(width:w,height:h)
            .background(c.isPressed ? Color.orange:c.isHovered ? .white:paper)
            .clipShape(RoundedRectangle(cornerRadius:min(w,h)*0.21))
            .overlay(RoundedRectangle(cornerRadius:min(w,h)*0.21).strokeBorder(c.isPopupOpen ? seal:sea.opacity(0.45),lineWidth:c.isPopupOpen ? 2.5:1))
            .tileValue(b.tea.name+" "+value)
        }
    }
}

struct TeaPanel: View {
    let c:PopupContext
    @ObservedObject var m=Teapot.shared
    var body:some View {
        let b=c.isPreview ? Brew.sample(c.previewState,c.previewExample):m.brew
        VStack(spacing:0) {
            HStack {
                Text("Tea Steeper").font(.system(size:23,weight:.bold,design:.serif))
                Spacer()
                Button {m.update{$0.alerts.toggle()}} label:{
                    Label(b.alerts ? "Alerts on":"Alerts off",systemImage:b.alerts ? "bell.fill":"bell.slash")
                        .font(.system(size:12,weight:.semibold)).padding(6)
                }
            }.padding(.horizontal,19).frame(height:54)
            if b.editing {editor(b)}
            else {
                TimelineView(.periodic(from:.now,by:b.end == nil || c.isPreview ? 3600:1)){tick in
                    main(b,c.isPreview ? Date(timeIntervalSince1970:0):tick.date)
                }
            }
        }.foregroundStyle(paper).buttonStyle(.plain).frame(width:380,height:430,alignment:.top)
        .background(ink).disabled(!c.isPreview && !m.loaded)
        .overlay {
            if !m.loaded && !c.isPreview && !m.error.isEmpty {
                Button(m.error){Task{await m.load()}}.padding().background(ink)
            }
        }
    }
    func main(_ b:Brew,_ now:Date)->some View {
        let left=b.left(now)
        let running=b.end != nil && left>0
        let done=left==0
        let next=done && b.round<2
        return VStack(spacing:0){
            HStack(spacing:0){
                DMAnimation(c,fps:12){t in
                    b.art(now,t)
                }.frame(width:180,height:148)
                VStack(spacing:6){
                    Text(done ? "POUR NOW":running ? "STEEPING":"STEEP TIME").tracking(1.8).font(.system(size:11,weight:.bold)).foregroundStyle(seal)
                    Text(done ? "Ready":Tea.clock(left)).font(.system(size:45,weight:.bold,design:.serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                    Label("\(b.tea.heat)°C  ·  \(Int((Double(b.tea.heat)*1.8+32).rounded()))°F",systemImage:"thermometer.medium").font(.system(size:14,weight:.semibold)).foregroundStyle(sea)
                }.frame(maxWidth:.infinity).padding(.bottom,32)
            }.padding(.horizontal,12).foregroundStyle(ink).background(IndigoWaves()).background(paper)
            VStack(spacing:12){
                HStack(spacing:10){
                    if running {
                        HStack(spacing:6) {
                            Image(systemName:"chevron.down").opacity(0.42)
                            Text(b.tea.name).font(.system(size:18,weight:.bold,design:.serif))
                                .foregroundStyle(paper).lineLimit(1)
                            Spacer()
                        }
                    } else {
                        Menu {
                            ForEach(b.teas.indices,id:\.self){i in
                                Button("\(b.teas[i].name) · \(b.teas[i].heat)°C"){m.update{$0.select(i)}}
                            }
                        } label:{
                            HStack {
                                Text(b.tea.name).font(.system(size:18,weight:.bold,design:.serif)).lineLimit(1)
                                Spacer()
                                Image(systemName:"chevron.down")
                            }.padding(.horizontal,12).frame(height:38).background(sea,in:RoundedRectangle(cornerRadius:8))
                        }.menuStyle(.borderlessButton).menuIndicator(.hidden)
                    }
                    Button("Add tea"){m.update{$0.editing=true}}.frame(width:76,height:38).overlay(RoundedRectangle(cornerRadius:8).stroke(paper.opacity(0.5)))
                        .disabled(running)
                }
                HStack(spacing:8){
                    ForEach(0..<3,id:\.self){i in
                        Button {m.update{$0.round=i;$0.end=nil}} label:{
                            VStack(spacing:3){
                                Text(["First","Second","Third"][i]).font(.system(size:12,weight:.medium))
                                Text(Tea.clock(b.tea.times[i])).font(.system(size:18,weight:.bold,design:.serif)).monospacedDigit()
                            }.frame(maxWidth:.infinity).frame(height:56)
                            .foregroundStyle(i==b.round ? ink:paper)
                            .background(i==b.round ? paper:sea.opacity(0.55),in:RoundedRectangle(cornerRadius:8))
                        }.allowsHitTesting(!running).accessibilityHidden(running)
                    }
                }
                Button {
                    m.update{v in
                        if running || (done && !next){v.end=nil;if done{v.round=0}}
                        else {if next{v.round+=1};v.end=Date().addingTimeInterval(Double(v.duration))}
                    }
                } label:{
                    Text(running ? "Cancel steep":next ? "Start \(b.round==0 ? "second":"third") infusion":done ? "Reset pot":"Start steeping")
                    .font(.system(size:16,weight:.bold)).frame(maxWidth:.infinity).frame(height:42).foregroundStyle(.white).background(seal,in:RoundedRectangle(cornerRadius:9))
                }
                Text(!m.error.isEmpty ? m.error:done ? "Remove the leaves to stop steeping.":running ? (b.alerts ? "A notification will let you know when to pour.":"Alerts off • Keep an eye on the timer."):"Choose an infusion, then add water and start.")
                    .font(.system(size:12)).foregroundStyle(paper.opacity(0.88))
            }.padding(18)
        }
    }
    func field(_ i:Int,_ b:Brew)->some View {
        TextField("",text:Binding(get:{b.draft[i]},set:{s in m.update{$0.draft[i]=String(s.prefix(i==0 ? 25:6))}}))
            .textFieldStyle(.plain).padding(10).foregroundStyle(ink).background(paper,in:RoundedRectangle(cornerRadius:7))
    }
    func editor(_ b:Brew)->some View {
        VStack(alignment:.leading,spacing:16){
            Text("Custom tea").font(.system(size:22,weight:.bold,design:.serif))
            HStack{
                VStack(alignment:.leading){Text("Tea name");field(0,b)}
                VStack(alignment:.leading){Text("Water °C");field(1,b)}.frame(width:87)
            }
            HStack {
                ForEach(0..<3,id:\.self){i in
                    VStack(alignment:.leading){Text(["First","Second","Third"][i]);field(i+2,b)}
                }
            }
            Text("Use 1–100°C and minutes:seconds from 0:05 to 59:59.").font(.system(size:12))
            HStack {
                Button("Cancel"){m.update{$0.editing=false}}.frame(width:90,height:44)
                Button {guard let tea=b.recipe else{return};m.update{v in v.custom.append(tea);v.select(v.teas.count-1);v.editing=false;v.draft=Brew().draft}} label:{
                    Text("Save tea").bold().frame(maxWidth:.infinity).frame(height:44).background(seal,in:RoundedRectangle(cornerRadius:8))
                }.disabled(b.recipe==nil).opacity(b.recipe==nil ? 0.55:1)
            }
        }.padding(20)
    }
}
