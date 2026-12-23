import SwiftUI
import DockMagicKit

struct GhostPopup: View {
    let c: PopupContext
    @ObservedObject var model: GhostModel
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var sweptID: UUID?
    var violet: Color { t.hue(.violet, .text) }
    var glow: Color { t.hue(.violet, .mark) }
    var extra: CGFloat { max(0, c.size.height - 544) }
    var mono: Font { .system(size: 12, weight: .medium, design: .monospaced) }
    var originalHeight: CGFloat { 80 + extra * 0.40 }
    var detailHeight: CGFloat { 92 + extra * 0.12 }

    var progress: Double {
        if reduce { return 1 }
        if c.isPreview { return c.previewExample == "UV sweep" ? 0.55 : 1 }
        return sweptID == model.scan?.id ? 1 : 0
    }

    var body: some View {
        VStack(spacing: 16) {
            HStack(spacing: 10) {
                GhostIcon(size: 24)
                Text("Ghost Characters").font(DMDesign.popupTitle)
                Spacer()
                if model.writeError {
                    Button("Save failed · Retry") { model.save() }.foregroundStyle(t.warning)
                } else {
                    Label(model.temporary ? "Session only" : "Local only", systemImage: "lock.fill")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(t.secondaryText)
                        .help(model.temporary ? "Storage unavailable. This text stays in memory." :
                                "Only this draft is kept on this device. Clear erases it.")
                }
                if !model.draft.text.isEmpty {
                    Button { model.change("") } label: { Label("Clear", systemImage: "xmark.circle") }
                        .buttonStyle(.borderless).foregroundStyle(t.secondaryText)
                }
            }.frame(height: 28)
            if model.phase == .loading {
                notice("Reading your last check", "Opening the draft saved on this device.")
            } else if model.phase == .failed {
                VStack(spacing: 16) {
                    Spacer()
                    Image(systemName: "exclamationmark.triangle").font(.system(size: 32)).foregroundStyle(t.warning)
                    Text("Couldn’t read the saved draft").font(DMDesign.popupTitle)
                    Text("Try again or check a new value without overwriting the saved draft.")
                        .foregroundStyle(t.secondaryText)
                    HStack {
                        Button("Work without saving") { model.sessionOnly() }
                        Button("Retry") { model.restore() }.buttonStyle(.borderedProminent)
                    }
                    Spacer()
                }
            } else if let report = model.scan {
                if model.reviewing {
                    review(report)
                } else {
                    VStack(spacing: 16) {
                        original(report)
                        if report.points.isEmpty {
                            notice("Ready to inspect", "Paste a value above to reveal hidden spaces, controls and lookalikes.")
                        } else {
                            inspector(report)
                        }
                    }
                    .overlay {
                        if !report.points.isEmpty && !reduce {
                            UVBeam(progress: progress, editorHeight: originalHeight)
                                .id(report.id)
                                .padding(.top, 28)
                                .padding(.bottom, detailHeight + 12)
                                .allowsHitTesting(false).accessibilityHidden(true)
                        }
                    }
                    if !report.points.isEmpty {
                        footer(report)
                    } else {
                        Label(model.temporary ? "This draft stays in memory until you quit." : "One draft is saved on this device. Clear removes it.", systemImage: "internaldrive")
                            .font(DMDesign.popupCaption).foregroundStyle(t.secondaryText).frame(height: 32)
                    }
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(t.primaryText)
        .tint(t.accent)
        .onAppear {
            if !c.isPreview {
                model.reviewing = false
                model.start()
                model.resetCopy()
            }
        }
        .onDisappear { sweptID = nil }
        .task(id: model.scan?.id) {
            guard !c.isPreview, let report = model.scan, !report.points.isEmpty else { return }
            guard !reduce else { sweptID = report.id; return }
            // Coalesce a burst of typing. A new check or a closed popup cancels the wait.
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
            guard !Task.isCancelled, report.id == model.scan?.id else { return }
            withAnimation(.linear(duration: UVSweep.duration)) { sweptID = report.id }
        }
    }

    func notice(_ title: String, _ subtitle: String) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 16) {
                Image(systemName: "sparkle").offset(y: 12)
                GhostIcon(size: 52)
                Image(systemName: "sparkles").offset(y: -12)
            }.foregroundStyle(violet).padding(.bottom, 8)
            Text(title).font(.system(size: 17, weight: .semibold))
            Text(subtitle).font(DMDesign.popupBody).foregroundStyle(t.secondaryText)
                .multilineTextAlignment(.center).frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(RadialGradient(colors: [glow.opacity(0.12), glow.opacity(0.02)], center: .center,
                                   startRadius: 0, endRadius: 210), in: RoundedRectangle(cornerRadius: 12))
    }

    func measure(_ n: Int, _ unit: String) -> some View {
        HStack(spacing: 4) {
            Text(String(n)).fontWeight(.semibold).monospacedDigit()
            Text(n == 1 ? unit : unit + "s").foregroundStyle(t.secondaryText)
        }.font(.system(size: 12))
    }

    func original(_ report: Blacklight) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 14) {
                Text("Original").font(.system(size: 14, weight: .semibold))
                    .help(model.draft.checked.map { "Last checked " + $0.formatted(.iso8601) } ?? "Text to inspect")
                Spacer()
                if model.tooLong {
                    Text("Edit rejected. Maximum \(String(Blacklight.limit)) UTF-8 bytes.").foregroundStyle(t.warning)
                } else {
                    measure(report.characters, "character")
                    measure(report.points.count, "code point")
                    measure(report.bytes, "byte")
                }
            }.frame(height: 20)
            ZStack(alignment: .topLeading) {
                if c.isPreview {
                    ScrollView { Text(verbatim: model.draft.text).frame(maxWidth: .infinity, alignment: .leading) }.font(.system(size: 15, design: .monospaced)).padding(12)
                } else {
                    ValueEditor(model: model, value: model.draft.text, ink: t.primaryText, size: 15 + extra / 80)
                }
                if report.points.isEmpty {
                    Text("Type or paste text here   ⌘V").font(DMDesign.popupBody)
                        .foregroundStyle(t.secondaryText).padding(12).allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: originalHeight, alignment: .topLeading)
            .clipped()
            .background(t.raised, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(glow.opacity(0.34), lineWidth: 1))
        }
    }

    func inspector(_ r: Blacklight) -> some View {
        let filtered = model.onlyGhosts && !r.ghosts.isEmpty
        let count = filtered ? r.ghosts.count : r.points.count
        let index = r.points.indices.contains(model.selection) ? model.selection : 0
        let perPage = 20
        let ordinal = filtered ? (r.ghosts.firstIndex(of: index) ?? 0) : index
        let start = ordinal / perPage * perPage
        let end = min(start + perPage, count)
        return VStack(spacing: 12) {
            HStack(spacing: 10) {
                Text("Blacklight").font(.system(size: 15, weight: .semibold))
                if !r.ghosts.isEmpty {
                    Button {
                        if !filtered, r.fixes[index] == nil { model.selection = r.ghosts.first ?? 0 }
                        model.onlyGhosts = !filtered
                    } label: {
                        Label(filtered ? "Show all" : "Ghosts only", systemImage: filtered ? "square.grid.2x2" : "line.3.horizontal.decrease.circle")
                            .font(.system(size: 12, weight: .medium)).foregroundStyle(violet)
                            .padding(.horizontal, 9).frame(height: 26)
                            .background(glow.opacity(0.14), in: Capsule())
                    }.buttonStyle(.plain)
                }
                Spacer()
                if count > perPage {
                    pageButton("left", enabled: start > 0) {
                        let prev = max(0, start - perPage)
                        model.selection = filtered ? r.ghosts[prev] : prev
                    }
                    Text("\(String(start + 1))–\(String(end)) of \(String(count))").font(mono).foregroundStyle(t.secondaryText)
                    pageButton("right", enabled: end < count) {
                        if end < count { model.selection = filtered ? r.ghosts[end] : end }
                    }
                } else {
                    Text(filtered ? "Ghosts only" : "Select a code point").font(DMDesign.popupCaption).foregroundStyle(t.secondaryText)
                }
            }.frame(height: 28)
            VStack(spacing: 6) {
                ForEach(0..<2, id: \.self) { row in
                    HStack(spacing: 6) {
                        ForEach(0..<10, id: \.self) { col in
                            let i = start + row * 10 + col
                            if i < end {
                                cell(r, filtered ? r.ghosts[i] : i, column: col)
                            } else {
                                Color.clear.frame(maxWidth: .infinity, maxHeight: .infinity)
                            }
                        }
                    }
                }
            }
            .frame(maxHeight: .infinity)
            .id(r.id)
            .id(reduce)
            detail(r, index)
        }
    }

    func pageButton(_ direction: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "chevron." + direction).frame(width: 26, height: 26)
                .background(t.raised, in: RoundedRectangle(cornerRadius: 7))
        }.buttonStyle(.plain).disabled(!enabled).opacity(enabled ? 1 : 0.4)
            .accessibilityLabel(direction == "left" ? "Previous page" : "Next page")
    }

    func cell(_ r: Blacklight, _ i: Int, column: Int) -> some View {
        let selected = i == model.selection
        let ghost = r.fixes[i] != nil
        let label = r.label(i)
        let size: CGFloat = label.count > 1 ? 12 : 18 + extra / 50
        return Button { model.selection = i } label: {
            UVCell(label: label, position: i + 1, size: size, selected: selected,
                   column: column, ghost: ghost, progress: ghost ? progress : 1)
                .animation(reduce || c.isPreview ? nil : .easeOut(duration: 0.14), value: selected)
        }
        .buttonStyle(.plain)
        .help(Blacklight.name(r.points[i]))
        .accessibilityLabel("Position \(String(i + 1)), \(Blacklight.name(r.points[i]))")
    }

    func detail(_ r: Blacklight, _ i: Int) -> some View {
        let s = r.points[i]
        let fix = r.fixes[i]
        return HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 10) {
                    Text(Blacklight.code(s)).font(.system(size: 17, weight: .bold, design: .monospaced))
                        .foregroundStyle(violet)
                    Text("Position \(String(i + 1))").font(DMDesign.popupCaption).foregroundStyle(t.secondaryText)
                }
                Text(Blacklight.name(s)).font(.system(size: 13, weight: .semibold))
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            VStack(alignment: .trailing, spacing: 6) {
                Text("UTF-8").font(.system(size: 11, weight: .semibold)).foregroundStyle(t.secondaryText)
                Text(Blacklight.hex(s)).font(.system(size: 15, weight: .medium, design: .monospaced))
                if let fix {
                    Text(model.skipped.contains(i) ? "Keep" : fix.action)
                        .font(DMDesign.popupCaption).foregroundStyle(violet)
                }
            }.fixedSize()
        }.padding(.horizontal, 16).frame(height: detailHeight)
            .background(LinearGradient(colors: [glow.opacity(0.15), t.raised], startPoint: .leading, endPoint: .trailing),
                        in: RoundedRectangle(cornerRadius: 12))
    }

    func footer(_ r: Blacklight) -> some View {
        let n = r.ghosts.count
        return HStack {
            if n == 0 {
                Label("Clean", systemImage: "checkmark.circle.fill").foregroundStyle(t.positive)
                Spacer()
                copyButton(model.draft.text, title: "Copy original")
            } else {
                GhostIcon(size: 18)
                Text(verbatim: r.ghostCountLabel).foregroundStyle(violet)
                Spacer()
                Button { model.resetCopy(); model.reviewing = true } label: {
                    Label("Review fixes", systemImage: "wand.and.stars").padding(.horizontal, 6)
                }.keyboardShortcut("r", modifiers: .command).buttonStyle(.borderedProminent).controlSize(.large)
            }
        }.font(.system(size: 14, weight: .semibold)).frame(height: 36)
    }

    func copyButton(_ value: String, title: String) -> some View {
        HStack(spacing: 10) {
            if !model.copyMessage.isEmpty {
                Text(model.copyMessage).font(DMDesign.popupCaption)
                    .foregroundStyle(model.copyMessage == "Copied" ? t.positive : t.warning)
            }
            Button { model.copy(value) } label: {
                Label(title, systemImage: "doc.on.doc").padding(.horizontal, 6)
            }.buttonStyle(.borderedProminent).controlSize(.large)
                .keyboardShortcut("c", modifiers: [.command, .shift])
        }
    }

    func review(_ r: Blacklight) -> some View {
        let result = r.cleaned(skipping: model.skipped)
        let applied = r.ghosts.count - model.skipped.count
        return VStack(spacing: 12) {
            HStack {
                Text("Preview").font(.system(size: 15, weight: .semibold))
                Spacer()
                measure(result.utf8.count, "byte")
            }
            ScrollView {
                Text(verbatim: result.isEmpty ? "The result is empty." : result)
                    .font(.system(size: 15, design: .monospaced)).textSelection(.enabled)
                    .foregroundStyle(result.isEmpty ? t.secondaryText : t.primaryText)
                    .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }
            .frame(height: 76 + extra * 0.36)
            .background(t.raised, in: RoundedRectangle(cornerRadius: 10))
            HStack {
                Text("Fixes").font(.system(size: 15, weight: .semibold))
                Text("\(String(applied)) of \(String(r.ghosts.count)) selected").foregroundStyle(t.secondaryText)
                Spacer()
                Button("Select all") { model.skipped = []; model.fixesChanged() }.disabled(model.skipped.isEmpty)
                Button("Select none") { model.skipped = Set(r.ghosts); model.fixesChanged() }.disabled(applied == 0)
            }
            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(r.ghosts, id: \.self) { i in
                        fixRow(i, r.points[i], r.fixes[i] ?? GhostFix(tag: "", replacement: String(r.points[i])))
                    }
                }
            }
            HStack {
                Button { model.reviewing = false; model.resetCopy() } label: {
                    Label("Inspect original", systemImage: "chevron.left")
                }.controlSize(.large)
                Spacer()
                copyButton(result, title: applied == 0 ? "Copy original" : "Copy result")
            }.frame(height: 36)
        }
    }

    func fixRow(_ i: Int, _ s: Unicode.Scalar, _ fix: GhostFix) -> some View {
        let on = !model.skipped.contains(i)
        return Button {
            if on { model.skipped.insert(i) } else { model.skipped.remove(i) }
            model.fixesChanged()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.square.fill" : "square").font(.system(size: 17))
                    .foregroundStyle(on ? violet : t.secondaryText)
                Text("#\(String(i + 1))").font(mono).frame(width: 52, alignment: .leading).foregroundStyle(t.secondaryText)
                Text(Blacklight.code(s)).font(mono).foregroundStyle(violet)
                Text(Blacklight.name(s)).font(.system(size: 12, weight: .medium)).multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text(on ? fix.action : "Keep").font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .foregroundStyle(on ? violet : t.secondaryText).fixedSize()
            }.padding(.horizontal, 12).padding(.vertical, 8).frame(minHeight: 38)
                .background(on ? glow.opacity(0.12) : t.raised, in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityValue(on ? "Selected" : "Skipped")
    }
}
