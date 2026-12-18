import SwiftUI

enum Questions {
    static var prompts: [String] {
        [
            L("Which place do you want to visit next?"),
            L("Which friend would you love to see again?"),
            L("What do you hope to learn?"),
            L("Which tiny detail of home will you remember?"),
            L("What song will bring you back to today?"),
            L("What will you be proud of?"),
            L("What will your ideal Sunday look like?"),
            L("What dream are you ready to chase?"),
        ]
    }
    static var topics: [String] {
        [L("Travel"), L("Friends"), L("Skills"), L("At home"), L("Music"), L("Goals"), L("Sunday"), L("Dreams")]
    }
    static let days = [7, 30, 90, 180, 365]
}

enum PlayMode: CaseIterable, Hashable {
    case memory, question, moments, anniversary

    var gem: Int {
        switch self {
        case .memory: 0
        case .question: 14
        case .moments: 15
        case .anniversary: 12
        }
    }

    var title: String {
        switch self {
        case .memory: L("Memory Spin")
        case .question: L("Question Machine")
        case .moments: L("Three Moments")
        case .anniversary: L("On This Day")
        }
    }

    var summary: String {
        switch self {
        case .memory: L("Spin your photos and hold your favorites.")
        case .question: L("Get a prompt for your next vault.")
        case .moments: L("Make a collage from three memories.")
        case .anniversary: L("See this date in years past.")
        }
    }

    var instructions: [String] {
        switch self {
        case .memory:
            [
                L("Start with three different photos from opened vaults. From a memory box, you’ll only see photos from that box."),
                L("Tap a photo to view it. Tap its padlock to keep it in place, then tap Spin to shuffle the other photos."),
                L("If Spin is dimmed, unlock a reel or turn off Favorite photos only to give the reels more choices."),
            ]
        case .question:
            [
                L("Tap Spin a question to get a new question, a time to wait and a vault type. Spin again to try another idea."),
                L("Tap Use this prompt to start a letter or prediction. Write your answer and adjust the opening date before sealing it."),
            ]
        case .moments:
            [
                L("The collage shows three different photos from opened vaults and the date each was added."),
                L("Tap Shuffle to change the selection or order. To use only favorites, mark at least three photos as favorites first."),
                L("Tap Export collage to save or share the three photos as one image."),
            ]
        case .anniversary:
            [
                L("Look back at vaults created and photos added on this day in past years. Only opened vaults count."),
                L("Tap a vault to read it or a photo to see it up close. If nothing appears yet, write a letter for next year."),
            ]
        }
    }
}

private struct PlayHelpButton: View {
    let current: PlayMode
    @State private var showing = false

    var body: some View {
        Button(L("How to play"), systemImage: "questionmark") { showing = true }
            .sheet(isPresented: $showing) {
                NavigationStack {
                    Feed {
                        guide(current)
                        ForEach(PlayMode.allCases.filter { $0 != current }, id: \.self) { mode in
                            guide(mode)
                        }
                    }
                    .page(L("How to play"))
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(L("Done")) { showing = false }
                        }
                    }
                }
            }
    }

    private func guide(_ mode: PlayMode) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Gem(mode.gem, 36)
                Text(mode.title).font(.title3.bold()).foregroundStyle(Color.gold)
            }
            ForEach(mode.instructions, id: \.self) { text in
                Text(text).font(.body)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .plate()
    }
}

struct Playroom: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Feed {
            SlotEntry()
            ForEach(PlayMode.allCases, id: \.self) { mode in
                Button {
                    store.path.append(.play(mode))
                } label: {
                    HStack(spacing: 16) {
                        Gem(mode.gem, 72)
                        VStack(alignment: .leading, spacing: 6) {
                            Text(mode.title).font(.headline)
                            Text(mode.summary).font(.subheadline).foregroundStyle(Color.soft)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right").foregroundStyle(Color.gold)
                    }.plate()
                }.buttonStyle(.plain)
            }
            Text(L("Only opened vaults appear here.")).font(.footnote).foregroundStyle(Color.soft)
        }.navigationTitle(L("Playroom"))
    }
}

struct Activity: View {
    let mode: PlayMode
    var boxPhotos: [Photo]?
    @EnvironmentObject var store: Store
    var body: some View {
        Group {
            switch mode {
            case .memory: PhotoGame(photos: boxPhotos ?? store.memories, collage: false)
            case .question: QuestionGame()
            case .moments: PhotoGame(photos: store.memories, collage: true)
            case .anniversary: Anniversary()
            }
        }.page(mode.title)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { PlayHelpButton(current: mode) } }
    }
}

struct Anniversary: View {
    @EnvironmentObject var store: Store
    @State var selected: Photo?
    func matches(_ d: Date) -> Bool {
        let cal = Calendar.current
        return cal.component(.year, from: d) < cal.component(.year, from: Date())
            && cal.dateComponents([.month, .day], from: d) == cal.dateComponents([.month, .day], from: Date())
    }
    var body: some View {
        let photos = store.memories.filter { matches($0.date) }
        let vaults = store.all.filter { $0.isOpen && matches($0.created) }
        Feed {
            Text(Date().formatted(.dateTime.month(.wide).day())).font(.largeTitle.bold())
            if photos.isEmpty && vaults.isEmpty {
                Blank(gem: 12, text: L("No memories on this date yet. Save one for next year."))
                Button(L("Write a letter")) { store.create(.letter, days: 365) }.buttonStyle(.bright)
            }
            ForEach(vaults) { v in VaultRow(v: v) }
            ForEach(Array(photos.enumerated()), id: \.offset) { _, p in
                Button {
                    selected = p
                } label: {
                    VStack {
                        Image(uiImage: store.photo(p)).resizable().scaledToFit().clipShape(
                            RoundedRectangle(cornerRadius: 16))
                        Text(p.date.stamp)
                    }.plate()
                }
            }
        }.sheet(item: $selected) { PhotoView(photo: $0) }
    }
}

struct QuestionGame: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var topic = 0
    @State var days = 30
    @State var kind = Kind.letter
    @State var code = [14, 9, 8]
    @State var spin = 0
    @State var busy = false
    var body: some View {
        Feed {
            Cabinet(finish: .royal, pack: .dream, code: $code, spin: spin, glow: true, animated: true).frame(
                maxWidth: 280)
            HStack {
                ForEach([Questions.topics[topic], "\(days) " + L("days"), kind.title], id: \.self) { title in
                    Text(title).font(.footnote.bold()).lineLimit(2).minimumScaleFactor(0.8).frame(
                        maxWidth: .infinity, minHeight: 34
                    ).plate()
                }
            }
            Text(Questions.prompts[topic]).font(.title3.bold()).multilineTextAlignment(.center).frame(
                minHeight: 75)
            Button {
                store.tick()
                busy = true
                spin += 1
                Task {
                    try? await Task.sleep(for: .seconds(reduced ? 0 : 0.7))
                    topic = (0..<Questions.prompts.count).filter { $0 != topic }.randomElement() ?? 1
                    days = Questions.days.randomElement() ?? 30
                    kind = Bool.random() ? .letter : .prediction
                    code = [
                        Pack.dream.icons[topic % 6], Pack.dream.icons[Questions.days.firstIndex(of: days) ?? 0],
                        kind == .letter ? 8 : 14,
                    ]
                    busy = false
                }
            } label: {
                Label(L("Spin a question"), systemImage: "arrow.triangle.2.circlepath")
            }.buttonStyle(.bright)
            Button(L("Use this prompt")) { store.create(kind, prompt: Questions.prompts[topic], days: days) }
                .buttonStyle(.dim)
        }.disabled(busy)
    }
}

struct PhotoGame: View {
    let photos: [Photo]
    let collage: Bool
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var chosen = [Photo]()
    @State var held: Set<Int> = []
    @State var selected: Photo?
    @State var sharing = false
    @State var image: UIImage?
    @State var spinning = false
    @State var starOnly = false
    var pool: [Photo] {
        var seen = Set<String>()
        return photos.filter { (!starOnly || $0.star) && seen.insert($0.id).inserted }
    }
    var body: some View {
        Feed {
            if photos.contains(where: \.star) {
                Toggle(L("Favorite photos only"), isOn: $starOnly).tint(.purple)
                    .disabled(spinning).onChange(of: starOnly) {
                        held = []
                        chosen = Array(pool.shuffled().prefix(3))
                    }
            }
            if pool.count < 3 || chosen.count < 3 {
                Blank(gem: 15, text: L("Choose at least three different photos from opened vaults."))
                Button(L("Create a memory box")) { store.create(.box) }.buttonStyle(.bright)
            } else {
                if collage {
                    Triptych(pics: chosen.map { store.photo($0) }, dates: chosen.map(\.date))
                        .clipShape(RoundedRectangle(cornerRadius: 20))
                } else {
                    photoReels
                    HStack(spacing: 7) {
                        ForEach(0..<3, id: \.self) { i in
                            Button {
                                if held.contains(i) { held.remove(i) } else { held.insert(i) }
                                store.tick()
                            } label: {
                                Image(systemName: held.contains(i) ? "lock.fill" : "lock.open").pill(
                                    held.contains(i)
                                ).frame(maxWidth: .infinity)
                            }
                        }
                    }.padding(.horizontal, 26).disabled(spinning)
                    Text(L("Tap a photo to view it. Lock a reel to keep it.")).font(.subheadline).foregroundStyle(
                        Color.soft)
                }
                let canShuffle = held.count < 3 && pool.count - held.count > 1
                Button {
                    shuffle()
                } label: {
                    Label(collage ? L("Shuffle") : L("Spin"), systemImage: "arrow.triangle.2.circlepath")
                }.buttonStyle(.bright).disabled(spinning || !canShuffle).opacity(canShuffle ? 1 : 0.45)
                if collage {
                    Button {
                        let render = ImageRenderer(
                            content: Triptych(
                                pics: chosen.map { store.photo($0, full: true) }, dates: chosen.map(\.date)
                            ).frame(width: 360))
                        render.scale = 3
                        image = render.uiImage
                        sharing = image != nil
                    } label: {
                        Label(L("Export collage"), systemImage: "square.and.arrow.up")
                    }.buttonStyle(.dim).disabled(spinning)
                }
            }
        }.onAppear { if chosen.isEmpty { chosen = Array(pool.shuffled().prefix(3)) } }
            .sheet(item: $selected) { PhotoView(photo: $0) }
            .sheet(isPresented: $sharing) { if let image { Share(items: [image]) } }
    }
    var photoReels: some View {
        GeometryReader { geo in
            let size = geo.size.width
            ZStack {
                Image("Frame").resizable()
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { i in
                        Button {
                            selected = chosen[i]
                        } label: {
                            ZStack {
                                Image(uiImage: store.photo(chosen[i])).resizable().scaledToFill()
                                    .frame(width: size * 0.268, height: size * 0.59)
                                    .id(chosen[i].id)
                                    .transition(
                                        .asymmetric(insertion: .move(edge: .top), removal: .move(edge: .bottom)))
                            }.frame(width: size * 0.268, height: size * 0.59)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                                .contentShape(Rectangle())
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12).stroke(
                                        held.contains(i) ? .yellow : .purple, lineWidth: 2))
                        }.buttonStyle(.plain)
                    }
                }.offset(y: size * 0.075)
            }
        }.aspectRatio(1, contentMode: .fit).disabled(spinning)
    }
    func shuffle() {
        spinning = true
        let original = chosen
        let fixed = Set(held.map { chosen[$0].id })
        let free = pool.filter { !fixed.contains($0.id) }
        let steps = reduced || collage ? 1 : 8
        Task {
            for i in 0..<steps {
                var options = free.shuffled()
                var result = chosen
                for j in 0..<3 where !held.contains(j) {
                    result[j] = options.remove(
                        at: options.firstIndex { $0.id != (i == steps - 1 ? original[j].id : chosen[j].id) } ?? 0)
                }
                withAnimation(reduced ? nil : .easeOut(duration: 0.11)) { chosen = result }
                if i % 3 == 0 { store.tick() }
                try? await Task.sleep(for: .milliseconds(85 + i * 10))
            }
            spinning = false
        }
    }
}
struct Triptych: View {
    let pics: [UIImage]
    let dates: [Date]
    var body: some View {
        VStack(spacing: 7) {
            ForEach(0..<3, id: \.self) { i in
                Rectangle().fill(.clear).aspectRatio(2.9, contentMode: .fit)
                    .overlay(Image(uiImage: pics[i]).resizable().scaledToFill()).clipped()
                    .overlay(alignment: .bottomTrailing) {
                        Text(dates[i].formatted(date: .abbreviated, time: .omitted)).font(.caption.bold())
                            .foregroundStyle(.white).padding(7).background(.black.opacity(0.67), in: Capsule())
                            .padding(6)
                    }
            }
            Logo()
        }.padding(10).background(Color.deep)
    }
}
