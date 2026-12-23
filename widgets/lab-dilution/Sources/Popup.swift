import SwiftUI
import DockMagicKit

struct BenchPopup: View {
    let c:PopupContext
    @ObservedObject var store = BenchStore.shared
    @State private var copied:String?
    @State private var removing: Int?
    var book: Book { c.isPreview ? (c.previewState == .empty ? Book():example(c.previewExample)):store.book }
    var recipe:Recipe {book.draft}
    func edit(_ change:(inout Recipe)->Void) {
        var b = book, r = b.draft
        change(&r)
        b.edit(r)
        store.commit(b)
        copied = nil
        removing = nil
    }
    func copy(_ r:Recipe) {
        Task { do { try await DM.copy(r.line)
        copied = r.line } catch { copied = "failed" } }
    }
    func action(_ title:String,_ strong:Bool = false,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            Text(title).font(.system(size:12,weight:.semibold))
                .padding(.horizontal,11).frame(height:28)
                .foregroundStyle(strong ? .white:blue)
                .background(strong ? blue:ice,in:Capsule())
        }.buttonStyle(.plain)
    }
    func field(_ title:String,_ key:WritableKeyPath<Recipe,String>?,_ unit:WritableKeyPath<Recipe,String>?)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).font(.system(size:12,weight:.semibold))
            HStack(spacing:4) {
                TextField("Enter value",text:Binding(get:{key.map { recipe[keyPath:$0] } ?? recipe.weight ?? ""},set:{ value in
                    edit {r in
                        if let key { r[keyPath:key] = value }
                        else {r.weight = value}
                    }
                })).textFieldStyle(.plain).font(.system(size:15,weight:.medium)).padding(.leading,10)
                if let unit {
                    Menu {
                        ForEach(unit == \Recipe.unit ? Recipe.volumes:Recipe.concentrations,id:\.self) { u in
                            Button(u) {edit {$0[keyPath:unit] = u}}
                        }
                    } label: {
                        HStack(spacing:5) {
                            Text(recipe[keyPath:unit])
                            Image(systemName:"chevron.down").font(.system(size:10))
                        }.frame(width:72,height:30).background(ice,in:RoundedRectangle(cornerRadius:7))
                    }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                } else {Text("g/mol").padding(.trailing,12)}
            }.frame(height:36).padding(.trailing,3).background(.white,in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).stroke(blue.opacity(0.26)))
        }
    }
    func result(_ label:String,_ value:String,_ fill:Double,_ color:Color)->some View {
        VStack(spacing:3) {
            let capacity = recipe.evaluation.mix.map { NSDecimalNumber(decimal:$0.stock+$0.water).doubleValue/1000 }
            let vessel = Vessel(level:fill,tint:color,flask:label != "Stock",capacity:capacity)
            reflected(vessel,scale:1)
            Text(label).font(.system(size:13,weight:.medium))
            Text(value).font(.system(size:22,weight:.bold)).lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth:.infinity)
    }
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed : !store.error.isEmpty
        let ready = c.isPreview ? !failed && c.previewState != .loading:store.ready
        VStack(alignment:.leading,spacing:9) {
            HStack {
                Text("Dilution Bench").font(.system(size:22,weight:.bold,design:.rounded))
                Spacer()
                Text("C₁ V₁  =  C₂ V₂").font(.system(size:15,weight:.medium,design:.serif)).foregroundStyle(blue)
            }
            if copied == "failed" {Text("Copy failed. Try again.").foregroundStyle(amber)}
            if failed && ready {
                HStack {
                    Text(store.error)
                    Spacer()
                    action("Retry") {
                        store.commit(book)
                    }
                }.foregroundStyle(amber)
            }
            if ready {
                editor
                Divider()
                HStack {
                    Text("Saved recipes").font(.system(size:15,weight:.bold))
                    Spacer()
                    action("New recipe") {edit {$0 = Recipe()}}
                }
                if book.saved.isEmpty {
                    Text("Save a dilution to reuse it here.").frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(.white.opacity(0.7),in:RoundedRectangle(cornerRadius:12))
                } else {
                    ScrollView {
                        LazyVStack(spacing:5) {
                            ForEach(Array(book.saved.enumerated()),id:\.offset) { i,r in
                                row(r,i)
                            }
                        }
                    }
                }
            } else {
                statusBench(failed)
            }
        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
        .font(.system(size:13)).foregroundStyle(ink)
        .background(LinearGradient(colors:[.white,.white,ice],startPoint:.top,endPoint:.bottom))
        .environment(\.colorScheme,.light)
        .task {if !c.isPreview {await store.load()}}
    }
    var editor:some View {
        let e = recipe.evaluation
        let m = e.mix
        let warning = m.map {$0.stock < 1} ?? ![recipe.stock,recipe.target,recipe.volume].contains("")
        return HStack(alignment:.top,spacing:16) {
            VStack(alignment:.leading,spacing:recipe.mixed ? 9:16) {
                field("Stock concentration",\.stock,\.from)
                field("Target concentration",\.target,\.to)
                field("Final volume",\.volume,\.unit)
                if recipe.mixed {field("Molecular weight",nil,nil)}
                HStack {
                    ForEach(["Water","Buffer"],id:\.self) { s in
                        action(s,recipe.liquid == s) {edit {$0.solvent = s}}
                    }
                }
            }.frame(width:202)
            VStack(spacing:8) {
                HStack(spacing:2) {
                    result("Stock",m?.first ?? "—",m?.ratio ?? 0,blue)
                    result(recipe.liquid,m?.second ?? "—",m.map {1-$0.ratio} ?? 0,aqua)
                }
                Text(e.note).font(.system(size:12,weight:.medium))
                    .foregroundStyle(warning ? amber:ink).multilineTextAlignment(.center)
                    .fixedSize(horizontal:false,vertical:true).frame(minHeight:42)
                HStack {
                    action(book.saved.contains(recipe) ? "Saved":"Save recipe",true) {
                        var b = book
                        b.save()
                        store.commit(b)
                        removing = nil
                    }.disabled(book.saved.contains(recipe))
                    action(copied == recipe.line ? "Copied":"Copy") {copy(recipe)}
                }.disabled(m == nil).opacity(m == nil ? 0.5:1)
            }.padding(.horizontal,6).padding(.vertical,6)
            .background(alignment:.top) { bench(scale:1) }
        }
    }
    func reflected(_ vessel:Vessel,scale:CGFloat)->some View {
        ZStack(alignment:.top) {
            vessel.frame(height:138*scale).scaleEffect(x:1,y:-1).opacity(0.38).blur(radius:1.2*scale)
                .offset(y:121*scale).frame(height:162*scale,alignment:.top)
                .mask(LinearGradient(stops:[.init(color:.white,location:0.82),.init(color:.clear,location:0.98)],startPoint:.top,endPoint:.bottom))
            vessel.frame(height:138*scale)
        }.frame(height:162*scale,alignment:.top)
    }
    func bench(scale:CGFloat,headroom:CGFloat = 0)->some View {
        VStack(spacing:0) {
            LinearGradient(colors:[ice,Color(red:0.76,green:0.88,blue:0.96)],startPoint:.top,endPoint:.bottom).frame(height:118*scale+headroom)
            LinearGradient(colors:[.white,ice,.white],startPoint:.top,endPoint:.bottom).frame(height:40*scale)
            LinearGradient(colors:[blue.opacity(0.42),ice,Color.white,blue.opacity(0.26)],startPoint:.top,endPoint:.bottom).frame(height:8*scale)
                .shadow(color:ink.opacity(0.19),radius:2,y:2)
        }.clipShape(RoundedRectangle(cornerRadius:12))
    }
    func statusBench(_ failed:Bool)->some View {
        GeometryReader { bounds in
            let scale: CGFloat = 1.82
            let space = bounds.size.height-166*scale
            ZStack(alignment:.top) {
                bench(scale:scale,headroom:space)
                VStack(spacing:0) {
                    VStack(spacing:10) {
                        Text(failed ? "Recipes unavailable":"Loading recipes")
                            .font(.system(size:18,weight:.semibold,design:.rounded))
                        if failed {
                            Text(c.isPreview ? "Couldn’t read recipes. Stored data is unchanged.":store.error)
                                .foregroundStyle(amber).multilineTextAlignment(.center)
                            action("Retry",true) {Task {await store.load()}}
                        }
                    }.padding(.horizontal,16).frame(height:space+6*scale)
                    HStack(spacing:16) {
                        reflected(Vessel(level:0),scale:scale)
                        reflected(Vessel(level:0,tint:aqua,flask:true),scale:scale)
                    }.padding(.horizontal,16)
                }
            }
        }
    }
    func row(_ r:Recipe,_ i:Int)->some View {
        HStack {
            VStack(alignment:.leading,spacing:3) {
                Text(r.title).fontWeight(.semibold)
                if let m = r.evaluation.mix {
                    Text("\(m.first) stock + \(m.second) \(r.liquid.lowercased())").foregroundStyle(blue)
                } else {Text("Review values").foregroundStyle(amber)}
            }.fixedSize(horizontal:false,vertical:true)
            Spacer()
            if removing == i {
                action("Cancel") {removing = nil}
                action("Remove") {
                    var b = book
                    if b.saved.indices.contains(i), b.saved[i] == r {b.saved.remove(at:i); store.commit(b)}
                    removing = nil
                }
            } else {
                action("Use") {edit {$0 = r}}
                action(copied == r.line ? "Copied":"Copy") {copy(r)}.disabled(r.evaluation.mix == nil)
                Button {removing = i} label: {Image(systemName:"trash").frame(width:24,height:28)}.buttonStyle(.plain).accessibilityLabel("Remove recipe")
            }
        }.padding(9).background(.white,in:RoundedRectangle(cornerRadius:10))
    }
}
