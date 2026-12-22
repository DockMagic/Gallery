import DockMagicKit
import SwiftUI

struct FolderPopup: View {
    let c: PopupContext
    @ObservedObject var model: FolderModel
    @State private var history = false
    @State private var jump = 0
    var showingHistory: Bool { history || (c.isPreview && c.previewExample == "History") }
    var doc: Document { model.document }
    var empty: Bool { model.source.isEmpty }
    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:12) {
                Seal(icon:!model.ready ? "clock" : doc.valid ? "checkmark" : doc.issue == nil ? "arrow.down" : "xmark",tint:doc.issue == nil ? Ink.mint : Ink.coral,size:23)
                TitleStencil()
                Ruler().padding(.horizontal,4)
                if !showingHistory && !empty {
                    Tool(title:"Clear",icon:"trash") { model.edit("") }
                }
                Tool(title:showingHistory ? "Editor" : "History",icon:showingHistory ? "arrow.uturn.left" : "clock.arrow.circlepath") {
                    history.toggle()
                }.disabled(!model.ready)
            }.frame(height:32).padding(.horizontal,3).background(Ink.paper)
            if showingHistory {
                historyPanel
            } else if !model.ready {
                welcome
            } else {
                HStack(spacing:12) {
                    VStack(spacing:0) {
                        if !empty {
                            HStack(spacing:6) {
                                DraftLabel("Source")
                                Spacer(minLength:0)
                                Tool(title:"Format",icon:"text.alignleft") { model.format(minify:false) }
                                    .keyboardShortcut("f",modifiers:[.command,.shift]).disabled(!doc.valid)
                                Tool(title:"Minify",icon:"arrow.right.and.line.vertical.and.arrow.left") { model.format(minify:true) }
                                    .disabled(!doc.valid)
                            }.padding(.horizontal,10).frame(height:42).background(Ink.paper)
                        }
                        ZStack {
                            SourcePane(model:model,jump:jump)
                            if empty { welcome.allowsHitTesting(false) }
                        }.frame(maxWidth:.infinity,maxHeight:.infinity)
                        if !empty {
                            Ink.line.frame(height:1)
                            HStack {
                                Text("\(model.source.utf8.count.formatted()) bytes")
                                    .font(Ink.mono(11)).foregroundStyle(Ink.faint)
                                Spacer()
                                Tool(title:"Copy JSON",icon:"doc.on.doc") { model.copy(model.source,what:"Source") }
                            }.padding(.horizontal,10).frame(height:44)
                        }
                    }.panel()
                    if doc.valid {
                        TreePane(model:model,preview:c.isPreview,query:c.isPreview && c.previewExample == "Search" ? "unit" : "")
                            .id(model.revision)
                            .frame(width:(c.size.width-44)*0.48)
                    } else if let error = doc.issue {
                        problem(error).frame(width:(c.size.width-44)*0.43)
                    }
                }
            }
            footer
        }
        .padding(16)
        .foregroundStyle(.white)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(Sheet())
        .environment(\.colorScheme,.dark)
        .task { if !c.isPreview { await model.load() } }
    }

    var welcome: some View {
        VStack(spacing:12) {
            FolderDrawing()
            Text(model.ready ? "Paste JSON to begin" : "Opening JSON Folder")
                .font(.system(size:21,weight:.semibold))
            if model.ready {
                HStack(spacing:6) {
                    Text("Press")
                    Text("⌘ V").font(Ink.mono(13)).padding(.horizontal,6).padding(.vertical,3)
                        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Ink.faint))
                    Text("or click here to type")
                }.foregroundStyle(Ink.faint)
            } else { Text("Checking local history").foregroundStyle(Ink.faint) }
        }.font(.system(size:14))
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Ink.panel)
            .overlay {
                Canvas { ctx,s in
                    for x in [21,s.width-21] {
                        for y in [21,s.height-21] {
                            var p = Path()
                            p.move(to:CGPoint(x:x-6,y:y)); p.addLine(to:CGPoint(x:x+6,y:y))
                            p.move(to:CGPoint(x:x,y:y-6)); p.addLine(to:CGPoint(x:x,y:y+6))
                            ctx.stroke(p,with:.color(Ink.faint.opacity(0.65)),lineWidth:1)
                        }
                    }
                }
            }.panel()
    }
    func problem(_ issue: Issue) -> some View {
        VStack(alignment:.leading,spacing:13) {
            HStack(spacing:8) {
                Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(Ink.coral)
                DraftLabel(issue.limit ? "Size limit" : "Syntax error")
                Spacer()
            }.padding(.horizontal,12).frame(height:42).background(Ink.paper)
            VStack(alignment:.leading,spacing:12) {
                if !issue.limit {
                    Text("Line \(issue.line)").font(Ink.mono(23,.bold)).foregroundStyle(Ink.coral)
                    Text("Column \(issue.column)").font(Ink.mono(14))
                }
                Text(issue.message).font(.system(size:15,weight:.medium)).fixedSize(horizontal:false,vertical:true)
                if !issue.limit {
                    Tool(title:"Go to error",icon:"scope",primary:true) { jump += 1 }
                }
            }.padding(.horizontal,16).padding(.vertical,6)
            Spacer(minLength:0)
        }.panel()
    }

    var footer: some View {
        HStack(spacing:8) {
            Group {
                if !model.storageWarning.isEmpty {
                    Label(model.storageWarning,systemImage:"exclamationmark.triangle")
                } else if !model.notice.isEmpty {
                    Text(model.notice)
                } else if showingHistory {
                    Label("Stored only on this Mac",systemImage:"lock")
                } else if doc.valid {
                    Image(systemName:"checkmark.circle.fill").foregroundStyle(Ink.mint)
                    Text("Valid JSON")
                    Text("·  \(doc.keys) \(doc.keys == 1 ? "key" : "keys")").foregroundStyle(Ink.faint)
                } else if doc.issue != nil {
                    Label(doc.issue!.limit ? "Document too large" : "Invalid JSON",systemImage:"exclamationmark.circle.fill")
                } else {
                    Label(empty ? "Local processing" : "Waiting for a JSON value",systemImage:"lock")
                }
            }.font(.system(size:13,weight:.semibold))
            Spacer(minLength:2)
            if !showingHistory && doc.valid {
                Tool(title:"Save file",icon:"square.and.arrow.down",primary:true) { model.export() }.keyboardShortcut("s")
            } else if !showingHistory && model.ready {
                Text(model.archive.enabled ? "History on" : "History off").font(Ink.mono(12)).foregroundStyle(Ink.faint)
            }
        }.frame(height:33).padding(.horizontal,3).background(Ink.paper)
    }
    func snippet(_ entry: String) -> String {
        let prefix = entry.prefix(40)
        let text = prefix.split(whereSeparator: { $0.isNewline }).joined(separator:" ")
        return text + (prefix.endIndex < entry.endIndex ? "…" : "")
    }
    var historyPanel: some View {
        VStack(spacing:0) {
            HStack {
                DraftLabel("Paste history")
                Spacer()
                Toggle("Keep last five pastes",isOn: Binding(get:{ model.archive.enabled },set:{
                    model.archive.toggle($0)
                    model.save()
                })).toggleStyle(.switch).controlSize(.small).font(.system(size:13,weight:.semibold))
                    .disabled(model.storageWarning.contains("read"))
            }.padding(.horizontal,16).frame(height:46).background(Ink.paper)
            if !model.storageWarning.isEmpty {
                Tool(title:"Retry",icon:"arrow.clockwise") {
                    if model.storageWarning.contains("read") {
                        history = false
                        model.ready = false
                        Task { await model.load() }
                    } else { model.save() }
                }.padding(.top,8)
            }
            if model.archive.entries.isEmpty {
                VStack(spacing:10) {
                    Image(systemName:"clock.arrow.circlepath").font(.system(size:32))
                    Text(model.archive.enabled ? "No pastes yet" : "History is off").font(.system(size:18,weight:.semibold))
                    Text("When enabled, pastes up to 900 KB appear here.").foregroundStyle(Ink.faint)
                }.frame(maxWidth:.infinity,maxHeight:.infinity)
            } else {
                ScrollView {
                    VStack(spacing:7) {
                        ForEach(Array(model.archive.entries.enumerated()),id:\.offset) { index, entry in
                            Button {
                                model.edit(entry,paste:true,restore:true)
                                history = false
                            } label: {
                                HStack(spacing:10) {
                                    Text("\(index+1)").foregroundStyle(Ink.faint)
                                    Text(verbatim:snippet(entry)).lineLimit(1)
                                    Spacer()
                                    Text("\(entry.utf8.count) bytes").foregroundStyle(Ink.faint).fixedSize()
                                    Image(systemName:"arrow.uturn.left")
                                }.font(Ink.mono(12)).padding(12).background(Ink.deep,in:RoundedRectangle(cornerRadius:6))
                            }.buttonStyle(.plain).help("Open in editor")
                        }
                    }.padding(12)
                }
            }
            HStack {
                Text("Turning history off deletes saved pastes.").foregroundStyle(Ink.faint)
                Spacer()
                Tool(title:"Clear history",icon:"trash") {
                    model.archive.entries = []
                    model.save()
                }.disabled(model.archive.entries.isEmpty)
            }.padding(12)
        }.font(.system(size:13)).panel()
    }
}
