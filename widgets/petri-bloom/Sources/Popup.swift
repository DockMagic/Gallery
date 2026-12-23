import SwiftUI
import DockMagicKit

struct BloomPopup: View {
    let c: PopupContext
    @ObservedObject var model: Bench
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var erase = false
    @State private var confirm = false
    @State private var exporting = false
    @State private var message = ""

    var body: some View {
        let tint = model.stain.light
        VStack(spacing:12) {
            HStack(spacing:12) {
                Text("Petri Bloom").font(.system(size:29,weight:.medium,design:.serif))
                if model.usable {
                    Text("Gray–Scott").font(.system(size:13,weight:.medium)).foregroundStyle(tint)
                }
                Spacer()
                if model.unsaved {
                    Button("Retry save") { model.save() }.buttonStyle(.plain).foregroundStyle(tint)
                }
                if model.usable {
                    Button { export() } label: {
                        Label(exporting ? "Saving" : "Save picture",systemImage:"square.and.arrow.down")
                            .padding(.horizontal,15).frame(height:34)
                    }.buttonStyle(LabButton(tint:tint,filled:true))
                        .disabled(exporting || !model.drops.isEmpty)
                }
            }.frame(height:36)
            HStack(spacing:23) {
                VStack(spacing:8) {
                    Specimen(model:model,exposure:model.exposure)
                        .frame(width:358,height:358)
                        .shadow(color:.black.opacity(0.85),radius:10,y:8)
                        .contentShape(Circle())
                        .onTapGesture { location in
                            let d = 358.0*0.912
                            let p = CGPoint(x:(location.x-179)/d+0.5,y:(location.y-179)/d+0.5)
                            message = ""
                            confirm = false
                            model.tap(p,erase:erase,reduce:reduce)
                        }
                        .accessibilityLabel("Petri dish")
                    if model.usable {
                        Text(hint).font(.system(size:13)).foregroundStyle(.white.opacity(0.84))
                            .frame(height:19).lineLimit(1)
                        toolbar.frame(height:33)
                    }
                }.frame(width:362)
                Rectangle().fill(.white.opacity(0.11)).frame(width:1).padding(.vertical,4)
                if model.usable {
                    Controls(model:model).padding(.vertical,6)
                } else {
                    VStack(alignment:.leading,spacing:12) {
                        Text(model.stage == .loading ? "Opening dish" : "Dish unavailable")
                            .font(.system(size:21,weight:.medium,design:.serif))
                        Text(model.stage == .loading ? "Reading your saved pattern." : "Couldn’t read this dish. Your saved data is untouched.")
                            .font(.system(size:14)).foregroundStyle(.white.opacity(0.76)).fixedSize(horizontal:false,vertical:true)
                        if model.stage == .error {
                            Button { Task { await model.load() } } label: {
                                Text("Try again").padding(.horizontal,16).frame(height:34)
                            }.buttonStyle(LabButton(tint:tint,filled:true))
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
            }.frame(maxHeight:.infinity)
        }.padding(.horizontal,22).padding(.vertical,16)
         .frame(width:c.size.width,height:c.size.height)
         .foregroundStyle(Color(rgb:0xfff6ed))
         .background {
             ZStack {
                 LinearGradient(colors:[Color(rgb:0x281e23),Color(rgb:0x130f15),Color(rgb:0x211a1e)],startPoint:.topLeading,endPoint:.bottomTrailing)
                 RadialGradient(colors:[tint.opacity(0.16),.clear],center:UnitPoint(x:0.30,y:0.49),startRadius:70,endRadius:265)
                 if let grain = Photo.grain {
                     Image(decorative:grain,scale:1).resizable().opacity(0.034)
                 }
             }
         }
         .background {
             if !c.isPreview && !reduce && (model.stage == .active || !model.drops.isEmpty) {
                 DMAnimation(c,fps:model.drops.isEmpty ? 10 : 30) { seconds in
                     Color.clear.onChange(of:seconds) { _,_ in model.tick() }
                 }
             }
         }
         .task { if !c.isPreview { await model.load() } }
         .onChange(of:reduce) { _,on in if on { model.landAll() } }
         .onChange(of:model.stage) { _,stage in if stage == .empty { erase = false; confirm = false } }
         .onAppear { if !c.isPreview { model.open() } }
         .onDisappear { if !c.isPreview { model.close() } }
    }
    var hint: String {
        if model.unsaved { return "Changes haven’t been saved yet." }
        if !message.isEmpty { return message }
        if confirm { return "Clear the entire dish?" }
        if erase { return "Click the pattern to erase a patch." }
        if model.stage == .still { return "At rest · Click to add a seed." }
        if reduce && model.stage == .active { return "Click to seed or use Step to grow." }
        return "Click the agar to drop a seed."
    }
    func tool(_ title: String, _ icon: String, selected: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action:action) {
            HStack(spacing:5) {
                Image(systemName:icon)
                Text(title)
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.buttonStyle(LabButton(tint:model.stain.light,selected:selected))
    }
    var toolbar: some View {
        HStack(spacing:7) {
            if confirm {
                tool("Cancel","xmark") { confirm = false }
                tool("Clear dish","trash",selected:true) {
                    confirm = false
                    model.clear()
                }
            } else {
                tool("Undo","arrow.uturn.backward") { message = ""; model.undo() }
                    .disabled(model.history.isEmpty && model.drops.last?.landed != false)
                tool(erase ? "Seed" : "Erase",erase ? "eyedropper" : "eraser",selected:erase) {
                    message = ""
                    erase.toggle()
                }.disabled(model.stage == .empty)
                tool("Clear","trash") { message = ""; confirm = true }.disabled(model.stage == .empty)
                if reduce {
                    tool("Step","forward.frame") { message = ""; model.step(100) }.disabled(model.stage != .active)
                }
            }
        }
    }
    func export() {
        exporting = true
        message = ""
        Task { @MainActor in
            defer { exporting = false }
            do { try await model.savePicture() }
            catch DMError.cancelled { return }
            catch DMError.permissionDenied { message = "Allow file saving to export a picture." }
            catch { message = "Couldn’t save the picture. Try again." }
        }
    }
}
