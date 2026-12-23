import SwiftUI

struct Wristband: View {
    let plan: Plan
    let phase: Phase
    let preview: CGFloat?
    let setMiles: (Bool) -> Void
    @State private var passed = 0
    private let lip: CGFloat = 18
    private let headerHeight: CGFloat = 136

    var body: some View {
        GeometryReader { geometry in
            let band = plan.band
            let available = geometry.size.height - headerHeight - lip
            let folds = FoldSequence.checkpoints(band?.count ?? 0, height:available)
            let paperHeight = band == nil ? geometry.size.height : headerHeight + folds.paperHeight + lip
            Unrolling(key: band == nil ? nil : plan.movement, sequence:folds, preview:preview) { progress in
                VStack(spacing:0) {
                    header
                    if let band {
                        columns(band.unit.uppercased(),"LEG","ELAPSED")
                            .font(.stamp(12)).frame(height:23)
                            .background(Color.ink.opacity(0.14))
                            .overlay(alignment:.bottom) { Perforation() }
                        FoldingPaper(sequence:folds, progress:progress, lip:lip) { index in
                            if index < min(FoldSequence.visibleRows,band.count) {
                                checkpoint(band.leg(index+1),height:folds.heights[index])
                            } else {
                                VStack(spacing:0) {
                                    if band.count > FoldSequence.visibleRows {
                                        moreLabel(band.count-FoldSequence.visibleRows)
                                    }
                                    Spacer(minLength:0)
                                    finish(band)
                                }.background(Stock(yellow:true))
                            }
                        } open: {
                            VStack(spacing:0) {
                                checkpointList(band, rowHeight:folds.heights[0]).id(plan.movement)
                                finish(band)
                            }.background(Stock(yellow:true))
                        }
                    } else {
                        empty
                        Lip(turns:0).frame(height:lip)
                    }
                }
                .frame(width:geometry.size.width, height:paperHeight)
                .background(Stock(yellow:true))
                .overlay {
                    LinearGradient(stops:[.init(color:.black.opacity(0.18),location:0),
                                          .init(color:.white.opacity(0.16),location:0.02),
                                          .init(color:.clear,location:0.08),
                                          .init(color:.clear,location:0.93),
                                          .init(color:.black.opacity(0.13),location:1)],
                                   startPoint:.leading,endPoint:.trailing)
                    .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius:14))
            }.frame(maxHeight:.infinity,alignment:.center)
        }.onChange(of:plan.movement) { _,_ in passed = 0 }
    }

    @ViewBuilder private var header: some View {
        HStack(spacing:10) {
            ForEach(0..<7,id:\.self) { _ in
                Capsule().fill(Color.ink).frame(width:15,height:8)
                    .overlay(Capsule().strokeBorder(.black.opacity(0.6),lineWidth:1))
                    .shadow(color:.white.opacity(0.95),radius:0,y:1)
            }
        }.frame(height:32)
        HStack(spacing:6) {
            Checks().frame(width:32,height:18)
            Text("PACE BAND").font(.bib(27)).italic()
            Checks().frame(width:32,height:18)
        }
        .frame(maxWidth:.infinity).frame(height:38)
        .foregroundStyle(Color.gold).background(Color.ink)
        if phase == .ready {
            HStack(spacing:6) {
                ForEach([false,true],id:\.self) { mi in
                    Button { setMiles(mi) } label: {
                        Text(mi ? "Miles" : "Kilometres").frame(maxWidth:.infinity)
                    }.buttonStyle(TicketButton(active:mi == plan.miles))
                }
            }.padding(.horizontal,12).frame(height:43)
        }
    }

    @ViewBuilder private var empty: some View {
        Tear()
        Spacer()
        Image(systemName:"figure.run").font(.system(size:68,weight:.black)).padding(.bottom,10)
        Text(phase == .failed ? "Band unavailable" : phase == .loading ? "Reading plan" :
                plan.km == nil ? "Check distance" : "Your pace band").font(.bib(26))
        Text(phase == .failed ? "Try opening your plan again." : phase == .loading ? "Looking for saved splits." :
                plan.km == nil ? "Enter 0.1 to 1000 km with up to four decimal places." :
                "Choose a finish time or use a recent race to predict one.")
            .lineLimit(4).multilineTextAlignment(.center)
            .font(.system(size:14,weight:.medium)).padding(.horizontal,18).padding(.top,6)
        Spacer()
        Tear()
        Checks().frame(height:36).padding(.vertical,14)
    }

    func checkpoint(_ row: Leg, height: CGFloat) -> some View {
        let size = min(28, 17 + max(0,height-26)*0.30)
        return columns(row.mark,Band.clock(row.duration),Band.clock(row.elapsed))
            .font(size > 20 ? .bib(size) : .stamp(size)).monospacedDigit()
            .padding(.bottom,2).frame(height:height)
            .foregroundStyle(row.last ? Color.stock : .ink)
            .background(row.last ? Color.brick : row.id.isMultiple(of:2) ? .white.opacity(0.29) : .clear)
            .background(Stock(yellow:true))
            .overlay(alignment:.bottom) { Perforation() }
    }

    @ViewBuilder func finish(_ band: Band) -> some View {
        Tear()
        HStack {
            Image(systemName:"flag.checkered")
            Text("FINISH").font(.stamp(15))
            Spacer()
            Text(Band.clock(band.total)).font(.bib(29))
        }.padding(.horizontal,15).frame(height:FoldSequence.finishHeight-4)
    }

    func moreLabel(_ more: Int) -> some View {
        Label(more > 0 ? "+\(more) more splits" : "Back to start",
              systemImage:more > 0 ? "arrow.down" : "arrow.up")
            .font(.stamp(12)).frame(maxWidth:.infinity,minHeight:22)
            .contentShape(Rectangle())
    }

    @ViewBuilder func checkpointList(_ band: Band, rowHeight: CGFloat) -> some View {
        let visible = FoldSequence.visibleRows
        if band.count <= visible {
            VStack(spacing:0) {
                ForEach(1...band.count,id:\.self) { i in
                    checkpoint(band.leg(i),height:rowHeight)
                }
            }
        } else {
            ScrollViewReader { proxy in
                VStack(spacing:0) {
                    ScrollView {
                        LazyVStack(spacing:0) {
                            ForEach(1...band.count,id:\.self) { i in
                                checkpoint(band.leg(i),height:rowHeight).id(i)
                            }
                        }
                        .background(GeometryReader { g in
                            Color.clear.preference(key:BandOffset.self, value:g.frame(in:.named("checkpoints")).minY)
                        })
                    }.coordinateSpace(name:"checkpoints")
                        .frame(height:CGFloat(visible)*rowHeight)
                        .onPreferenceChange(BandOffset.self) { y in
                            if y.isFinite && rowHeight > 0 {
                                passed = Int(min(CGFloat(band.count),max(0,-y/rowHeight)))
                            }
                        }
                    let more = max(0,band.count-visible-passed)
                    Button {
                        proxy.scrollTo(more > 0 ? band.count : 1,anchor:more > 0 ? .bottom : .top)
                    } label: { moreLabel(more) }.buttonStyle(.plain)
                    Spacer(minLength:0)
                }
            }
        }
    }

    func columns(_ a: String, _ b: String, _ c: String) -> some View {
        HStack(spacing: 5) {
            Text(a).frame(width:54,alignment:.leading)
            Text(b).frame(width:65,alignment:.trailing)
            Text(c).fontWeight(.black).frame(maxWidth:.infinity,alignment:.trailing)
        }.minimumScaleFactor(0.65).padding(.leading,12).padding(.trailing,16)
    }
}

private struct BandOffset: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
