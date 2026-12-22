import SwiftUI
import DockMagicKit

struct Shopping: View {
    @Binding var plan: Planner
    let key: String
    @State private var feedback = ""
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        let items = plan.groceries(key)
        let checked = plan.weeks[key]?.checked ?? []
        VStack(spacing:0) {
            Text("Shopping list").font(.custom("Noteworthy-Bold",size:22))
                .padding(.top,28).frame(height:65)
            if items.isEmpty {
                Spacer()
                ZStack {
                    FoodArt(drawing:.greens).frame(width:72,height:72).rotationEffect(.degrees(-12)).offset(x:-20,y:-10)
                    FoodArt(drawing:.tomato).frame(width:47,height:47).rotationEffect(.degrees(9)).offset(x:24,y:8)
                }
                Text("Nothing to buy yet").font(.round(15,.bold)).padding(.top,4)
                Text("Plan a meal to add its ingredients here.").font(.round(14,.medium))
                    .foregroundStyle(Color.muted).multilineTextAlignment(.center).padding(.top,5).padding(.horizontal,10)
                Spacer()
            } else {
                Text("\(items.count - checked.count) of \(items.count) left").font(.round(12,.bold)).foregroundStyle(Color.muted)
                    .padding(.bottom,8)
                Divider().background(Color.pop.opacity(0.65))
                ScrollView {
                    VStack(spacing:0) {
                        ForEach(items) { item in
                            let done = checked.contains(item.id)
                            Button {
                                plan.toggle(item.id,in:key)
                                feedback = ""
                            } label: {
                                HStack(spacing:7) {
                                    Image(systemName:done ? "checkmark.square.fill" : "square")
                                        .font(.system(size:16,weight:.medium))
                                        .foregroundStyle(done ? Color.ocean : Color.muted)
                                        .animation(reduce ? nil : .easeOut(duration:0.18),value:done)
                                    Text(item.name).font(.round(14,.medium)).multilineTextAlignment(.leading)
                                        .foregroundStyle(done ? Color.muted : Color.ink)
                                        .fixedSize(horizontal:false,vertical:true)
                                    Spacer(minLength:0)
                                    if item.uses > 1 {
                                        Text("×\(item.uses)").font(.round(12,.bold)).foregroundStyle(Color.muted)
                                            .help("Used in \(item.uses) meals")
                                    }
                                }.padding(.vertical,6).padding(.horizontal,2)
                                    .frame(minHeight:33.5).contentShape(Rectangle())
                            }.accessibilityValue(done ? "Checked" : "Unchecked")
                            Divider().background(Color(rgb:0x99c1d0).opacity(0.5))
                        }
                    }.padding(.trailing,5)
                }.frame(height:272)
                Spacer(minLength:0)
            }
            Button {
                let text = plan.listText(key)
                Task { @MainActor in
                    do { try await DM.copy(text); feedback = "Copied" }
                    catch { feedback = "Try again" }
                    try? await Task.sleep(for:.seconds(1.5))
                    feedback = ""
                }
            } label: {
                Label(feedback.isEmpty ? "Copy list" : feedback,systemImage:feedback == "Copied" ? "checkmark" : "doc.on.doc")
                    .font(.round(14,.bold)).foregroundStyle(.white)
                    .frame(maxWidth:.infinity).frame(height:35)
                    .background(Color.ocean,in:RoundedRectangle(cornerRadius:9))
            }.disabled(items.isEmpty).padding(.top,10)
        }
        .padding(.horizontal,15).padding(.bottom,16)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background {
            ZStack {
                RoundedRectangle(cornerRadius:3).fill(Color(rgb:0xfff2c9)).rotationEffect(.degrees(-1.9))
                    .shadow(color:.ink.opacity(0.16),radius:4,y:4)
                RoundedRectangle(cornerRadius:3)
                    .fill(LinearGradient(colors:[Color(rgb:0xfff7d8),Color(rgb:0xfffef2),Color(rgb:0xfff7da)],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .shadow(color:.ink.opacity(0.21),radius:2,y:2)
            }
        }.overlay(alignment:.top) {
            FoodArt(drawing:nil).frame(width:56,height:56).rotationEffect(.degrees(10))
                .shadow(color:.ink.opacity(0.3),radius:2,y:4).offset(y:-23)
        }
    }
}

struct Editor: View {
    @Binding var plan: Planner
    let onClose: (String?) -> Void
    var preview = false
    @State private var confirming = false
    @FocusState private var focused: Bool
    private var dish: Dish { plan.draft ?? Dish() }
    private var exists: Bool { plan.dish(dish.id) != nil }
    private func field(_ path: WritableKeyPath<Dish,String>) -> Binding<String> {
        Binding(get:{ dish[keyPath:path] },set:{ plan.draft?[keyPath:path] = $0 })
    }
    private func close() { plan.draft = nil; onClose(nil) }
    private var outline: some View {
        RoundedRectangle(cornerRadius:9).fill(.white)
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color.muted.opacity(0.4)))
    }
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack {
                Text(exists ? "Edit dish" : "New dish").font(.round(23,.heavy))
                Spacer()
                Magnet(dish:Dish(name:clean(dish.name).isEmpty ? "Your dish" : clean(dish.name),drawing:dish.drawing))
                    .frame(width:169,height:48)
            }
            VStack(alignment:.leading,spacing:6) {
                Text("Dish name").font(.round(14,.bold))
                TextField("Tomato soup",text:field(\.name)).textFieldStyle(.plain).focused($focused)
                    .padding(10).background(outline)
            }
            VStack(alignment:.leading,spacing:6) {
                Text("Ingredients").font(.round(14,.bold))
                Text("Separate items with commas or put one on each line.").font(.round(13,.medium)).foregroundStyle(Color.muted)
                TextEditor(text:field(\.ingredients)).opacity(preview ? 0 : 1).font(.round(14,.medium)).scrollContentBackground(.hidden)
                    .frame(height:72).padding(7).background(outline)
                    .overlay(alignment:.topLeading) {
                        if preview { Text(dish.ingredients).padding(12).allowsHitTesting(false) }
                    }
            }
            Text("Magnet design").font(.round(14,.bold))
            HStack(spacing:9) {
                ForEach(Drawing.allCases,id:\.self) { drawing in
                    Button { plan.draft?.drawing = drawing } label: {
                        FoodArt(drawing:drawing).frame(width:32,height:32).padding(.bottom,2)
                            .frame(width:44,height:44)
                            .background(Rubber(color:drawing.tint,radius:10))
                            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(drawing == dish.drawing ? Color.ocean : .clear,lineWidth:2.5))
                    }.accessibilityLabel(drawing.rawValue.capitalized).help(drawing.rawValue.capitalized)
                }
            }
            Divider()
            if confirming {
                Text("Delete this magnet and remove its meals from every week?").font(.round(14,.bold))
                HStack {
                    Button("Keep dish") { confirming = false }
                    Spacer()
                    Button("Delete everywhere") { plan.delete(dish.id); onClose(nil) }.foregroundStyle(Color.pop)
                }.frame(height:36)
            } else {
                HStack(spacing:20) {
                    if exists {
                        Button("Delete dish") { confirming = true }.foregroundStyle(Color.pop)
                    }
                    Spacer()
                    Button("Cancel") { close() }
                    Button {
                        let id = dish.id
                        plan.commit()
                        onClose(id)
                    } label: {
                        Text(exists ? "Save changes" : "Make magnet").font(.round(14,.bold)).foregroundStyle(.white)
                            .padding(.horizontal,16).frame(height:36)
                            .background(Color.ocean,in:RoundedRectangle(cornerRadius:9))
                    }.disabled(!dish.valid).keyboardShortcut(.return,modifiers:.command)
                }
            }
        }.padding(24).frame(width:464)
            .background(Enamel(radius:18).shadow(color:.ink.opacity(0.28),radius:20,y:9))
            .onAppear { focused = true }
    }
}
