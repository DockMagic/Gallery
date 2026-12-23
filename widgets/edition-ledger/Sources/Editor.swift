import SwiftUI

struct Editor: View {
    @Binding var d: Draft
    let edition: Edition?
    let calendar: () -> Void
    let cancel: () -> Void
    let save: () -> Void
    let remove: () -> Void

    func field(_ title: String, _ value: Binding<String>) -> some View {
        VStack(alignment:.leading,spacing:5) {
            Legend(title)
            TextField("",text:value).textFieldStyle(.plain)
                .accessibilityLabel(title)
                .font(.custom("Georgia",size:16))
                .padding(.horizontal,9).frame(height:33)
                .background(.brown.opacity(0.065))
                .overlay(alignment:.bottom) { Ruling() }
        }
    }

    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            HStack(spacing:16) {
                ProofArt(edition:d.kind == .edition && !d.editing ? nil : edition,strip:16).frame(width:90,height:63)
                VStack(alignment:.leading,spacing:5) {
                    Text(d.kind == .edition ? d.editing ? "Edit edition" : "New edition" : d.editing ? "Edit impression" : "Record move")
                        .font(.custom("Georgia-Bold",size:23))
                    Text(d.kind == .edition ? "Artist’s proofs have their own numbering." : edition?.title ?? "")
                        .foregroundStyle(fadedInk).lineLimit(1)
                }
            }
            if d.kind == .edition {
                field("Print title",$d.title)
                field("Technique",$d.technique)
                field("Paper",$d.paper)
                HStack(spacing:16) {
                    field("Edition size",$d.size)
                    field("Artist’s proofs",$d.proofs)
                    field("Currency label",$d.currency)
                }
                Text("Each impression starts in the drawer. Changing the currency label won’t convert prices.")
                    .font(.system(size:12)).foregroundStyle(fadedInk)
            } else if let edition {
                HStack(alignment:.bottom,spacing:10) {
                    Button("Numbered") { d.proof = false }.buttonStyle(PressButton(solid:!d.proof))
                    Button("Artist’s proof") { d.proof = true }.buttonStyle(PressButton(solid:d.proof))
                        .disabled(edition.proofs == 0)
                    field("Number",$d.number).frame(width:122)
                    Text("of "+String(d.proof ? edition.proofs : edition.size)).font(.custom("Georgia",size:17)).padding(.bottom,6)
                }
                if let n = d.number.whole(), d.original != Slot(number:n, proof:d.proof),
                   let row = edition.record(Slot(number:n, proof:d.proof)) {
                    HStack {
                        Text("This number is already recorded.").foregroundStyle(cinnabar)
                        Button("Load saved details") { d = Draft.movement(edition,row.slot) }
                    }
                }
                VStack(alignment:.leading,spacing:6) {
                    Legend("Status")
                    HStack(spacing:8) {
                        ForEach(Place.allCases,id:\.self) { p in
                            Button(p.rawValue) { d.place = p }.buttonStyle(PressButton(solid:p == d.place))
                        }
                    }
                }
                field("Who has it",$d.who)
                HStack(alignment:.bottom,spacing:20) {
                    field("Price  "+edition.unit,$d.price)
                    VStack(alignment:.leading,spacing:6) {
                        Legend("Movement date")
                        HStack {
                            Button(d.date.label,action:calendar)
                            Button("Today") { d.date = .local() }
                        }
                    }
                }
                Text("Only sold impressions count toward sales. Prices on gallery copies are asking prices.")
                    .font(.system(size:12)).foregroundStyle(fadedInk)
            }
            Spacer(minLength:0)
            Ruling()
            HStack {
                if d.editing {
                    Button(d.kind == .edition ? "Delete edition" : "Delete record",action:remove)
                        .buttonStyle(PressButton(danger:true))
                }
                Spacer()
                Button("Cancel",action:cancel)
                Button(d.kind == .edition ? "Save edition" : "Save impression",action:save)
                    .buttonStyle(PressButton(solid:true)).keyboardShortcut(.defaultAction)
            }
        }
    }
}

struct PickerPage: View {
    @Binding var selection: Day
    let close: () -> Void
    @State private var displayed: Day?
    var body: some View {
        let d = displayed ?? selection
        VStack(spacing:15) {
            HStack {
                Text("Movement date").font(.custom("Georgia-Bold",size:23))
                Spacer()
                Button("Cancel",action:close)
            }
            HStack {
                Button("«") { displayed = d.shift(-12) }.accessibilityLabel("Previous year")
                Button("‹") { displayed = d.shift(-1) }.accessibilityLabel("Previous month")
                Text(d.monthName+" "+String(d.year)).font(.custom("Georgia",size:21)).frame(width:200)
                Button("›") { displayed = d.shift(1) }.accessibilityLabel("Next month")
                Button("»") { displayed = d.shift(12) }.accessibilityLabel("Next year")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(54)),count:7),spacing:6) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { day in Legend(day) }
                ForEach(0..<(d.offset+d.length),id:\.self) { i in
                    let n = i-d.offset+1
                    if n < 1 { Color.clear.frame(height:35) }
                    else {
                        let date = Day(year:d.year,month:d.month,day:n)
                        Button {
                            selection = date
                            close()
                        } label: {
                            Text(String(n)).font(.custom("Georgia-Bold",size:15))
                                .frame(width:48,height:35)
                                .foregroundStyle(selection == date ? cotton : midnightInk)
                                .background(selection == date ? cinnabar : Color.brown.opacity(0.08))
                        }.buttonStyle(.plain)
                    }
                }
            }
            Spacer(minLength:0)
            Button("Today") { selection = .local(); close() }.buttonStyle(PressButton(solid:true))
        }.padding(15)
    }
}
