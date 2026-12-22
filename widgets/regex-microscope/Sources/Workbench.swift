import SwiftUI
import DockMagicKit

extension View {
    func captionInk() -> some View {
        font(.system(size:11,weight:.bold,design:.monospaced)).tracking(1.2).foregroundStyle(Color.labelInk)
    }
    func plate(_ color: Color = .well, line: Color = .rim) -> some View {
        background(color, in: RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(line,lineWidth:1).allowsHitTesting(false))
    }
}

struct Workbench: View {
    let c: PopupContext
    @ObservedObject var lab: Lab
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    @State private var focus = false
    @State private var started = false
    @State private var jump = 0
    @State private var confirmation = ""
    @State private var toDelete: Slide?
    @FocusState private var patternActive: Bool
    private var input: Experiment { lab.item }
    private var total: Int { lab.reading.count }
    private var tight: Bool { c.size.height < 560 }
    private var stageHeight: CGFloat { c.size.height * 0.343 }
    private var current: [NSRange] {
        lab.reading.matches.indices.contains(lab.selected) ? lab.reading.matches[lab.selected] : []
    }
    private func binding(_ path: WritableKeyPath<Experiment,String>) -> Binding<String> {
        Binding(get:{ lab.item[keyPath:path] },set:{ value in
            var next = lab.item
            next[keyPath:path] = value
            lab.edit(next)
        })
    }
    private func copy(_ string: String) {
        Task { @MainActor in
            do { try await DM.copy(string); confirmation = "Copied" }
            catch { lab.warning = "Couldn’t copy the text." }
        }
    }
    private func load(_ experiment: Experiment) {
        lab.edit(experiment)
        lab.panel = .captures
        lab.selected = 0
        toDelete = nil
    }
    private func icon(_ symbol:String, _ label:String, action:@escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol).font(.system(size:14,weight:.medium))
                .frame(width:26,height:26).contentShape(Rectangle())
        }.accessibilityLabel(label).help(label)
    }

    var body: some View {
        VStack(spacing:tight ? 10 : 14) {
            header
            if lab.phase == .ready {
                pattern
                stage
                tabs
                Group {
                    switch lab.panel {
                    case .captures: captures
                    case .breakdown: breakdown
                    case .replace: replacement
                    case .reference: reference
                    case .saved: saved
                    }
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            } else {
                Spacer()
                Optic(value:nil,symbol:lab.phase == .loading ? "hourglass" : "exclamationmark",detail:true)
                    .frame(width:160,height:160)
                Text(lab.phase == .loading ? "Opening your slides" : "Couldn’t open the local library")
                    .font(.system(size:18,weight:.semibold))
                if lab.phase == .failed {
                    Button("Try again") { Task { await lab.load() } }.padding(10).plate(.rim)
                }
                Spacer()
            }
        }
        .font(.system(size:13,weight:.medium)).foregroundStyle(Color.frost)
        .buttonStyle(.plain).textFieldStyle(.plain)
        .padding(.horizontal,20).padding(.vertical,tight ? 16 : 20)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Color(ink:0x142636),.baseInk,.baseInk],startPoint:.topLeading,endPoint:.bottomTrailing))
        .environment(\.colorScheme,.dark)
        .task(id:input.pattern) {
            guard started else { started = true; return }
            guard !reduceMotion, !c.isPreview else { focus = false; return }
            withAnimation(.easeIn(duration:0.07)) { focus = true }
            do { try await Task.sleep(for:.milliseconds(85)) } catch { return }
            withAnimation(.easeOut(duration:0.34)) { focus = false }
        }
        .task(id:confirmation) {
            guard !confirmation.isEmpty else { return }
            do { try await Task.sleep(for:.seconds(1.6)) } catch { return }
            confirmation = ""
        }
    }

    private var header: some View {
        HStack(spacing:10) {
            Image(systemName:"scope").font(.system(size:26,weight:.medium)).foregroundStyle(Color.mintInk)
            Text("Regex Lens").font(.system(size:22,weight:.bold,design:.rounded))
            Spacer()
            if lab.phase == .ready {
                if !confirmation.isEmpty {
                    Label(confirmation,systemImage:"checkmark").foregroundStyle(Color.mintInk)
                }
                Button { lab.panel = .saved } label: {
                    Label("Saved \(lab.book.saved.count)",systemImage:"bookmark").padding(.horizontal,6).frame(height:32)
                }
                Button { lab.save(); if lab.warning == nil { confirmation = "Saved" } } label: {
                    Text("Save pattern").fontWeight(.bold).padding(.horizontal,14).frame(height:32)
                        .foregroundStyle(Color.well).background(Color.mintInk,in:RoundedRectangle(cornerRadius:8))
                }.disabled(!lab.canSave).opacity(lab.canSave ? 1 : 0.55).keyboardShortcut("s")
            }
        }.frame(height:32)
    }

    private var pattern: some View {
        VStack(spacing:6) {
            HStack(spacing:c.size.width < 600 ? 5 : 10) {
                Text("PATTERN").captionInk()
                Spacer()
                ForEach(Flag.allCases,id:\.self) { flag in
                    let on = input.flags.contains(flag)
                    Button { lab.toggle(flag) } label: {
                        HStack(spacing:5) {
                            Text(flag.rawValue).font(.system(size:13,weight:.bold,design:.monospaced))
                                .foregroundStyle(on ? Color.well : Color.labelInk)
                                .frame(width:20,height:20).background(on ? Color.mintInk : Color.rim.opacity(0.7),in:RoundedRectangle(cornerRadius:5))
                            Text(flag.title).font(.system(size:12,weight:.medium))
                                .foregroundStyle(on ? Color.frost : Color.labelInk)
                        }.frame(height:24).contentShape(Rectangle())
                    }.help(flag.detail).accessibilityValue(on ? "On" : "Off")
                }
            }
            HStack(spacing:8) {
                Text("/").foregroundStyle(Color.mintInk)
                TextField("Enter a regular expression",text:binding(\.pattern))
                    .focused($patternActive).lineLimit(1).disableAutocorrection(true)
                Text("/" + input.suffix).foregroundStyle(Color.mintInk)
                icon("doc.on.doc","Copy pattern") { copy(input.pattern) }.disabled(input.pattern.isEmpty)
            }.font(.system(size:17,weight:.medium,design:.monospaced)).padding(.horizontal,12)
                .frame(height:tight ? 40 : 46).plate(.well,line:lab.reading.error != nil ? .roseInk : patternActive ? .mintInk : .rim)
        }
    }

    private var stage: some View {
        HStack(spacing:14) {
            VStack(alignment:.leading,spacing:6) {
                HStack {
                    Text("TEST TEXT").captionInk()
                    Spacer()
                    if input.text.isEmpty {
                        Button("Load example") { load(Experiment.samples[0]) }.foregroundStyle(Color.mintInk)
                    } else {
                        Text(String(input.text.count) + (input.text.count == 1 ? " character" : " characters")).font(.system(size:12)).foregroundStyle(Color.labelInk)
                    }
                }.frame(height:20)
                ZStack(alignment:.topLeading) {
                    if input.text.isEmpty {
                        Text("Type or paste test text here").font(.system(size:14,design:.monospaced))
                            .foregroundStyle(Color.labelInk).padding(13)
                    }
                    Specimen(text:binding(\.text),matches:lab.reading.matches,selected:lab.selected,jump:jump)
                        .padding(3)
                }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).plate()
                if let warning = lab.warning {
                    HStack {
                        Text(warning).foregroundStyle(Color.goldInk).font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
                        Spacer()
                        if warning.hasPrefix("Local") { Button("Retry") { lab.retryWrite() } }
                        else { icon("xmark","Dismiss") { lab.warning = nil } }
                    }
                } else if let error = lab.reading.error {
                    Label(error,systemImage:"exclamationmark.triangle").font(.system(size:12)).foregroundStyle(Color.roseInk)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }
            VStack(spacing:6) {
                let d = stageHeight-34
                let count = lab.busy ? lab.previousCount : total
                Optic(value:lab.reading.error == nil ? count : nil,symbol:"exclamationmark",detail:true,focus:focus,seed:input.pattern.utf8.count)
                    .frame(width:d,height:d)
                HStack(spacing:5) {
                    icon("chevron.left","Previous match") { lab.step(-1); jump += 1 }.disabled(total < 2)
                    Text(lab.busy ? "Searching" : lab.reading.error != nil ? "Check input" : total == 0 ? "No match" : "\(lab.selected+1) of \(total)")
                        .monospacedDigit().font(.system(size:12,weight:.semibold)).lineLimit(1).frame(minWidth:68)
                    icon("chevron.right","Next match") { lab.step(1); jump += 1 }.disabled(total < 2)
                }.foregroundStyle(Color.labelInk)
            }.frame(width:max(166,stageHeight-24))
        }.frame(height:stageHeight)
    }

    private var tabs: some View {
        HStack(spacing:0) {
            ForEach(Panel.allCases,id:\.self) { panel in
                let active = lab.panel == panel
                Button { lab.panel = panel; toDelete = nil } label: {
                    Text(panel == .captures && current.count > 3 && current.count < 100 ? "Captures (\(current.count-1))" : panel.rawValue).font(.system(size:13,weight:active ? .bold : .medium))
                        .frame(maxWidth:.infinity).frame(height:34)
                        .foregroundStyle(active ? Color.mintInk : Color.labelInk)
                        .background(active ? Color.mintInk.opacity(0.10) : Color.clear,in:RoundedRectangle(cornerRadius:7))
                        .contentShape(Rectangle())
                }
            }
        }.padding(3).plate(.well)
    }

    @ViewBuilder private var captures: some View {
        if !current.isEmpty {
            GeometryReader { area in
                ScrollView {
                    LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:min(3,current.count)),spacing:10) {
                        ForEach(current.indices,id:\.self) { index in
                            capture(index,range:current[index],height:area.size.height-2)
                        }
                    }
                }
            }
        } else if input.pattern.isEmpty && input.text.isEmpty {
            examples
        } else {
            let invalid = lab.reading.error != nil
            let title = lab.busy ? "Searching" : invalid ? "Check the expression" : input.pattern.isEmpty ? "Enter a pattern" : input.text.isEmpty ? "Add some test text" : "No matches found"
            message(title, invalid ? "Open the cheat sheet for syntax examples." : "Use parentheses to put each captured part on its own slide.")
        }
    }

    private func capture(_ index:Int, range:NSRange, height:CGFloat) -> some View {
        let color = Color.stains[index % Color.stains.count]
        let name = lab.breakdown.names[index]
        let absent = range.location == NSNotFound
        let value = absent ? "" : (input.text as NSString).substring(with:range)
        let title = index == 0 ? "Full match" : "Group \(index)" + (name.map { " · \($0)" } ?? "")
        return VStack(alignment:.leading,spacing:4) {
            HStack(spacing:7) {
                Circle().fill(color).frame(width:8,height:8)
                Text(index == 0 ? "Full match" : "Group \(index)").font(.system(size:13,weight:.semibold)).help(title)
                Spacer(minLength:0)
                icon("doc.on.doc","Copy \(title)") { copy(value) }.disabled(value.isEmpty)
            }.foregroundStyle(color)
            if let name {
                ScrollView(.horizontal,showsIndicators:false) {
                    Text(name).font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(color).fixedSize().help(name)
                }.frame(height:16)
            }
            ScrollView([.vertical,.horizontal]) {
                Text(absent ? "Unmatched" : value.isEmpty ? "Empty" : value)
                    .font(.system(size:value.isEmpty ? 14 : 18,weight:.semibold,design:.monospaced))
                    .textSelection(.enabled).fixedSize().padding(.vertical,2)
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
            HStack {
                if absent { Text("Not captured") }
                else {
                    Text("Start " + String(range.location))
                    Spacer(minLength:2)
                    Text("Size " + String(range.length))
                }
            }.font(.system(size:11,weight:.medium)).monospacedDigit().foregroundStyle(Color.labelInk)
                .help("Position and length in UTF-16 units, starting at zero")
        }.padding(11).frame(height:height)
            .plate(color.opacity(0.085),line:color.opacity(0.36))
    }

    private var examples: some View {
        VStack(alignment:.leading,spacing:10) {
            Text("Try a sample slide").font(.system(size:15,weight:.semibold))
            HStack(spacing:10) {
                ForEach(Experiment.samples.indices,id:\.self) { i in
                    let color = Color.stains[i]
                    Button { load(Experiment.samples[i]) } label: {
                        VStack(alignment:.leading,spacing:8) {
                            HStack {
                                Image(systemName:["barcode","calendar","ruler"][i]).foregroundStyle(color).font(.system(size:19))
                                Spacer()
                                Image(systemName:"arrow.up.right").foregroundStyle(color)
                            }
                            Text(["Slide IDs","Dates","Measurements"][i]).font(.system(size:14,weight:.semibold))
                            Text(["ALP-042","2026-03-18","25 µm"][i]).foregroundStyle(color).font(.system(size:13,design:.monospaced))
                        }.padding(13).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                            .plate(color.opacity(0.08),line:color.opacity(0.34))
                    }
                }
            }
        }
    }

    private func message(_ title:String,_ detail:String) -> some View {
        VStack(spacing:8) {
            Text(title).font(.system(size:16,weight:.semibold))
            Text(detail).foregroundStyle(Color.labelInk).multilineTextAlignment(.center)
        }.frame(maxWidth:.infinity,maxHeight:.infinity).plate(.well)
    }

    private func row(_ token:String,_ meaning:String, tint:Color) -> some View {
        HStack(alignment:.top,spacing:16) {
            Text(token).font(.system(size:14,weight:.semibold,design:.monospaced))
                .foregroundStyle(tint).frame(width:130,alignment:.leading).textSelection(.enabled)
            Text(meaning).fixedSize(horizontal:false,vertical:true)
            Spacer()
        }.padding(.horizontal,12).padding(.vertical,8)
    }
    @ViewBuilder private var breakdown: some View {
        if input.pattern.isEmpty { message("No pattern yet","Enter a pattern to see what each piece does.") }
        else {
            let rows = lab.breakdown.rows
            ScrollView {
                LazyVStack(spacing:2) {
                    ForEach(rows.indices,id:\.self) { i in
                        row(rows[i].token,rows[i].meaning,tint:Color.stains[i%5])
                            .background(i.isMultiple(of:2) ? Color.rim.opacity(0.24) : Color.clear)
                    }
                    ForEach(Flag.allCases.filter(input.flags.contains),id:\.self) { flag in
                        row(flag.rawValue,flag.detail,tint:.goldInk)
                    }
                }
            }
        }
    }
    private var reference: some View {
        ScrollView {
            LazyVStack(spacing:2) {
                ForEach(Breakdown.guide.indices,id:\.self) { i in
                    let pair = Breakdown.guide[i]
                    row(pair.0,pair.1,tint:.mintInk)
                        .background(i.isMultiple(of:2) ? Color.rim.opacity(0.24) : Color.clear)
                }
            }
        }
    }
    private var replacement: some View {
        let preview = lab.reading.replacing(input)
        return VStack(alignment:.leading,spacing:8) {
            HStack {
                TextField("Replacement (blank removes matches)",text:binding(\.template))
                    .font(.system(size:14,design:.monospaced)).padding(10).plate()
                Button("Copy result") { copy(preview.text) }.disabled(preview.error != nil || lab.busy || preview.text.isEmpty)
                    .foregroundStyle(Color.mintInk).padding(.horizontal,6)
            }
            Text("$0 full match     $1, $2 groups     $$ literal dollar").font(.system(size:12)).foregroundStyle(Color.labelInk)
            ScrollView {
                Text(preview.error ?? (preview.text.isEmpty ? "Empty result" : preview.text))
                    .font(.system(size:14,design:.monospaced)).foregroundStyle(preview.error == nil ? Color.frost : Color.roseInk)
                    .textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(.horizontal,8)
            }.padding(4).plate()
        }
    }
    @ViewBuilder private var saved: some View {
        if lab.book.saved.isEmpty { message("No saved patterns","Choose Save pattern to keep a slide and show its count on the Dock.") }
        else {
            ScrollView {
                LazyVStack(spacing:6) {
                    ForEach(lab.book.saved) { slide in
                        HStack(spacing:8) {
                            Button { load(slide.item) } label: {
                                HStack {
                                    Text(slide.item.notation).font(.system(size:14,weight:.medium,design:.monospaced))
                                        .foregroundStyle(Color.mintInk).lineLimit(1).help(slide.item.notation)
                                    Spacer()
                                    Text("\(slide.count) " + (slide.count == 1 ? "match" : "matches")).foregroundStyle(Color.labelInk)
                                }.contentShape(Rectangle())
                            }
                            if toDelete == slide {
                                Button("Remove") { lab.remove(slide); toDelete = nil }.foregroundStyle(Color.roseInk)
                                Button("Cancel") { toDelete = nil }
                            } else {
                                icon("trash","Remove saved pattern") { toDelete = slide }
                            }
                        }.padding(.horizontal,12).frame(height:40).plate()
                    }
                }
            }
        }
    }
}
