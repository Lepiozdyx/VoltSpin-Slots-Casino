import SwiftUI

struct SlotPages: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var path = [SlotPage]()
    let root: SlotPage
    @Binding var draft: (Kind, String)?
    private var needsChoice: Bool {
        store.data.game.pending.map { $0.choice == nil } ?? false
    }

    var body: some View {
        NavigationStack(path: $path) {
            content(root)
                .navigationDestination(for: SlotPage.self) { content($0) }
        }
        .disabled(store.slotRetry != nil)
        .interactiveDismissDisabled(store.data.game.unread || store.slotRetry != nil)
        .safeAreaInset(edge: .bottom) {
            if let retry = store.slotRetry {
                VStack(spacing: 10) {
                    Text(L("Couldn't save. Check free space and try again."))
                    Button(L("slot.retry")) {
                        let exit = store.data.game.unread && !retry.unread
                        if store.saveGame(retry), exit { dismiss() }
                    }.buttonStyle(.bright)
                }.plate().padding()
            }
        }
    }

    private func close() {
        var game = store.data.game
        if game.unread, !needsChoice, root != .help {
            game.unread = false
            guard store.saveGame(game) else { return }
        }
        dismiss()
    }

    private func content(_ page: SlotPage) -> some View {
        Group {
            switch page {
            case .help: SlotGuide().page(L("How to play"))
            case .album: SlotAlbum().page(L("slot.album"))
            case .picture: NeonPicture().page("Neon Dreams")
            case .calendar: SlotCalendarPage(select: { path.append(.gift($0)) }, close: close).page(L("Calendar"))
            case .gift(let id):
                if let index = store.data.game.gifts.firstIndex(where: { $0.id == id }) {
                    SlotReward(index: index) { kind, prompt in
                        draft = (kind, prompt)
                        close()
                    }.page(L("slot.gift"))
                }
            }
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Done")) { close() }
            }
        }
    }
}

struct NeonCalendar: View {
    static let pictureRatio: CGFloat = 911.0 / 1726
    let opened: Int
    let current: Bool
    var mini = false
    var columns = 5
    var select: ((Int) -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var shine = false

    var body: some View {
        GeometryReader { geo in
            grid(in: geo.size)
        }
    }

    @ViewBuilder private func grid(in size: CGSize) -> some View {
        let gap: CGFloat = mini ? 0 : 2
        let rows = (15 + columns - 1) / columns
        let stepX = (size.width + gap) / CGFloat(columns)
        let stepY = (size.height + gap) / CGFloat(rows)
        // A temporary layout proposal may not even have room for the gaps.
        if stepX.isFinite, stepY.isFinite, stepX > gap, stepY > gap {
            ZStack {
                if opened == 15 {
                    picture(size)
                        .brightness(shine ? 0.18 : 0)
                        .onAppear {
                            if !mini && !reduced {
                                withAnimation(.easeInOut(duration: 0.65).repeatCount(2, autoreverses: true)) {
                                    shine = true
                                }
                            }
                        }
                }
                ForEach(0..<15, id: \.self) { i in
                    let today = current && i == opened
                    let active = i < opened || today
                    // The final day fills the rest of the row in the four-column calendar.
                    let span = i == 14 ? columns - i % columns : 1
                    let tile = CGRect(x: CGFloat(i % columns) * stepX, y: CGFloat(i / columns) * stepY,
                                      width: CGFloat(span) * stepX - gap, height: stepY - gap)
                    let rect = RoundedRectangle(cornerRadius: mini ? 2 : 9)
                    ZStack {
                        if opened == 15 {
                            Color.clear
                        } else {
                            if i < opened {
                                Color.clear.background {
                                    picture(size)
                                        .offset(x: size.width / 2 - tile.midX, y: size.height / 2 - tile.midY)
                                }.clipShape(rect)
                            } else {
                                cover(day: i + 1, today: today, size: min(stepX, stepY) - gap)
                                    .clipShape(rect)
                            }
                            rect.strokeBorder(today ? Color.gold : Color.orchid.opacity(0.48),
                                              lineWidth: mini ? 0.6 : today ? 2 : 1)
                        }
                    }
                    .frame(width: tile.width, height: tile.height)
                    .contentShape(Rectangle())
                    .onTapGesture { if active { select?(i) } }
                    .allowsHitTesting(select != nil && active)
                    .position(x: tile.midX, y: tile.midY)
                }
            }.clipShape(RoundedRectangle(cornerRadius: mini ? 6 : 13))
        }
    }

    private func picture(_ size: CGSize) -> some View {
        Image("NeonDreams").resizable().scaledToFill()
            .frame(width: size.width, height: size.height).clipped()
    }

    private func cover(day: Int, today: Bool, size: CGFloat) -> some View {
        LinearGradient(colors: today ? [.yellow, .orange, .brown] :
            [Color.panel, .purple.opacity(0.48), Color.deep],
            startPoint: .topLeading, endPoint: .bottomTrailing)
            .background(Color.deep)
            .overlay {
                if !mini {
                    VStack(spacing: min(10, size * 0.08)) {
                        Text("\(day)").font(.system(size: min(20, size * 0.28), weight: .bold, design: .rounded))
                            .foregroundStyle(today ? Color.deep : .white)
                        if today { Gem(11, size * 0.48) }
                        else {
                            Image(uiImage: Art.locks[0]).resizable().scaledToFit()
                                .frame(width: size * 0.44, height: size * 0.44)
                        }
                    }
                }
            }
    }
}

private struct SlotCalendarPage: View {
    @EnvironmentObject private var store: Store
    let select: (Int) -> Void
    let close: () -> Void
    var body: some View {
        let game = store.data.game
        let today = SlotDay(store.clock)
        let opened = game.opened(today)
        let gifts = game.gifts.suffix(opened)
        Feed {
            Text("\(game.season) · \(opened)/15").font(.title2.bold())
            NeonCalendar(opened: opened, current: game.available(today), columns: 4) { i in
                if i < opened { select(gifts[gifts.startIndex + i].id) }
                else { close() }
            }
            .aspectRatio(opened == 15 ? NeonCalendar.pictureRatio : 3.0 / 4, contentMode: .fit)
            .padding(.horizontal, 20 - feedInset)
            if opened == 15 {
                NavigationLink(value: SlotPage.picture) { Text(L("slot.picture")) }.buttonStyle(.bright)
            }
            Text(L(game.available(today) ? "slot.calendar.tip" : "slot.tomorrow"))
                .multilineTextAlignment(.center).foregroundStyle(Color.soft)
        }
    }
}

private struct SlotAlbum: View {
    @EnvironmentObject private var store: Store
    @State private var tab = 0
    var body: some View {
        let game = store.data.game
        Feed {
            Picker("", selection: $tab) {
                Text(L("slot.gifts")).tag(0)
                Image(systemName: "heart.fill").tag(1)
                Image(systemName: "photo.on.rectangle").tag(2)
                Image(systemName: "trophy.fill").tag(3)
            }.pickerStyle(.segmented)
            if tab == 3 {
                Text("\(L("Achievements")) · \(game.badges.count)/5").sectionHeading()
                ForEach(SlotBadge.allCases, id: \.self) { badge in
                    let won = game.badges.contains(badge)
                    HStack {
                        Gem(badge.gem, 43).saturation(won ? 1 : 0.25)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(L("slot.badge." + badge.rawValue)).bold()
                            Text(L("slot.rule." + badge.rawValue)).font(.footnote).foregroundStyle(Color.soft)
                        }
                        Spacer()
                        Image(systemName: won ? "checkmark.seal.fill" : "lock.fill").foregroundStyle(Color.gold)
                    }.plate(won)
                }
            } else if game.gifts.isEmpty {
                Blank(gem: 11, text: L("slot.empty"))
            } else if tab == 2 {
                Text(L("slot.pictures")).sectionHeading()
                if game.gifts.count < 15 { Blank(gem: 9, text: L("slot.frame.goal")) }
                ForEach(game.gifts.filter { $0.day == 15 }.reversed()) { gift in
                    NavigationLink(value: SlotPage.picture) {
                        HStack {
                            Image("NeonDreams").resizable().scaledToFit().frame(height: 135)
                            VStack {
                                Text("\(game.season) #\(gift.run)").bold()
                                Text(gift.date.label).font(.caption)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.plate()
                    }.buttonStyle(.plain)
                }
            } else if tab == 1 {
                Text(L("Favorites")).sectionHeading()
                if !game.gifts.contains(where: { $0.favorite }) { Blank(gem: 8, text: L("slot.fav.tip")) }
                ForEach(game.gifts.filter(\.favorite).reversed()) { gift in row(gift) }
            } else {
                if !game.seals.isEmpty {
                    Text(L("slot.seals")).sectionHeading()
                    Strip { ForEach(game.seals, id: \.self) { Gem($0, 46) } }
                }
                ForEach((1...(game.gifts.last?.run ?? 1)).reversed(), id: \.self) { run in
                    let list = game.gifts.filter { $0.run == run }
                    Text("\(game.season) #\(run) · \(list.count)/15").sectionHeading()
                    ForEach(list.reversed()) { gift in row(gift) }
                }
            }
        }
    }
    private func row(_ gift: SlotGift) -> some View {
        NavigationLink(value: SlotPage.gift(gift.id)) {
            HStack(spacing: 12) {
                Gem(gift.icon, 42)
                VStack(alignment: .leading, spacing: 5) {
                    Text(gift.title).font(.headline)
                    Text("\(L("slot.day")) \(gift.day) · \(gift.date.label)").font(.caption)
                        .foregroundStyle(Color.soft)
                }
                Spacer()
                if gift.favorite { Image(systemName: "heart.fill").foregroundStyle(.pink) }
                Image(systemName: "chevron.right").foregroundStyle(Color.gold)
            }.plate(gift.length >= 4)
        }.buttonStyle(.plain)
    }
}

struct NeonPicture: View {
    @State private var share = false
    var body: some View {
        Image("NeonDreams").resizable().scaledToFit()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .floatingAction {
                Button(L("slot.export"), systemImage: "square.and.arrow.up") { share = true }
            }.sheet(isPresented: $share) {
                if let art = UIImage(named: "NeonDreams") { Share(items: [art]) }
            }
    }
}
