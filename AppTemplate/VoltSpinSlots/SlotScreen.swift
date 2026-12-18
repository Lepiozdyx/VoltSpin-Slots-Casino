import SwiftUI

struct SlotEntry: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        let game = store.data.game
        let date = SlotDay(store.clock)
        Button {
            store.path.append(.slot)
        } label: {
            HStack(spacing: 16) {
                Gem(5, 72).shadow(color: .orange.opacity(0.5), radius: 10)
                VStack(alignment: .leading, spacing: 5) {
                    Text("Volt Spin Slot").font(.headline)
                    Text("\(game.season) · \(game.opened(date))/15").foregroundStyle(Color.soft)
                    Text(L(game.unread ? "slot.resume" : game.available(date) ? "slot.ready" : "slot.claimed"))
                        .font(.footnote.bold()).foregroundStyle(Color.gold)
                }.font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").foregroundStyle(Color.gold)
            }.plate(true)
        }.buttonStyle(.plain)
    }
}

enum SlotPage: Hashable, Identifiable {
    case help, calendar, album, gift(Int), picture
    var id: Self { self }
}

struct SlotScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var page: SlotPage?
    @State private var draft: (Kind, String)?
    @State private var positions = SlotBoard().stops.map(Double.init)
    @State private var highlight: SlotLine?
    @State private var achievement: SlotBadge?
    @State private var before: SlotGame?
    @State private var spinID = 0
    @State private var flying = false
    @State private var limited = false
    @State private var playDate = SlotDay()
    private var game: SlotGame { before ?? store.data.game }
    private var date: SlotDay { before == nil ? SlotDay(store.clock) : playDate }
    private var busy: Bool { before != nil }
    private var daily: Bool { game.available(date) }
    private var retry: Bool { store.slotRetry != nil }

    var body: some View {
        GeometryReader { geo in
            let height = geo.size.height
            let compact = height < 660
            let availableWidth = max(0, geo.size.width - 12)
            let width = min(availableWidth, max(235, height * 0.59))
            let size = min(144, max(92, height * 0.183))
            VStack(spacing: 0) {
                header
                Spacer(minLength: 2)
                SlotMachine(width: width, positions: positions, held: game.board.held, line: highlight,
                            touch: hold)
                    .allowsHitTesting(!busy && !retry && !game.unread)
                Spacer(minLength: 1)
                Text(message)
                    .font(.system(size: compact ? 15 : 17, weight: .bold, design: .rounded))
                    .foregroundStyle(highlight != nil || game.charge == 6 ? Color.gold : .white)
                    .lineLimit(2).minimumScaleFactor(0.72).multilineTextAlignment(.center)
                    .padding(.horizontal, 16).frame(height: compact ? 38 : 48)
                if game.unread {
                    Color.clear.frame(height: 27)
                } else if daily {
                    ChargeView(charge: game.charge)
                } else {
                    Label(L("slot.free"), systemImage: "infinity")
                        .font(.subheadline.bold()).foregroundStyle(Color.gold).frame(height: 27)
                }
                Spacer(minLength: 5)
                if retry || (!busy && game.unread) {
                    Button(L(retry ? "slot.retry" : "slot.resume")) {
                        if let pending = store.slotRetry, !store.saveGame(pending) { return }
                        restore()
                    }.buttonStyle(.bright).padding(.horizontal, 40).frame(height: size)
                } else {
                    Button(action: start) {
                        SpinDisc(size: size, spinning: busy)
                    }.buttonStyle(SpinPress()).disabled(busy)
                }
                Spacer(minLength: compact ? 6 : 14)
            }
            .frame(width: geo.size.width, height: height)
            .overlay(alignment: .topLeading) {
                if busy && game.available(date) && highlight != nil && !reduced {
                    Circle().fill(.white).frame(width: 13, height: 13)
                        .shadow(color: .yellow, radius: 4).shadow(color: .orange, radius: 12)
                        .position(x: flying ? 22 + CGFloat((game.day(date) - 1) % 5) * 14 : geo.size.width / 2,
                                  y: flying ? 17 + CGFloat((game.day(date) - 1) / 5) * 14 : height * 0.42)
                        .opacity(flying ? 1 : 0)
                }
            }
        }
        .page("Volt Spin Slot")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("How to play"), systemImage: "questionmark") { page = .help }.disabled(busy || retry)
            }
        }
        .sheet(item: $page, onDismiss: {
            if daily && game.charge == 0 { highlight = nil }
            if let draft {
                store.create(draft.0, prompt: draft.1)
                self.draft = nil
            }
        }) { root in
            SlotPages(root: root, draft: $draft)
        }
        .onAppear { if !busy { restore() } }
        .task(id: spinID) {
            guard let prior = before else { return }
            do { try await animate(prior) } catch {
                positions = store.data.game.board.stops.map(Double.init)
                before = nil
                achievement = nil
                flying = false
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Button { page = .calendar } label: {
                HStack(spacing: 10) {
                    NeonCalendar(opened: game.opened(date), current: daily, mini: true)
                        .frame(width: 70, height: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("\(game.season) · \(L("slot.day")) \(game.day(date))")
                            .font(.subheadline.bold()).lineLimit(1).minimumScaleFactor(0.7)
                        Text("\(game.opened(date))/15 " + L("slot.pieces"))
                            .font(.caption).foregroundStyle(Color.soft)
                    }
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }
            Button { page = .album } label: {
                VStack(spacing: 3) {
                    Image(systemName: "rectangle.stack.fill").font(.title3)
                    Text(L("slot.album")).font(.caption.bold())
                }.foregroundStyle(Color.gold).frame(minWidth: 50, minHeight: 44)
            }
        }.buttonStyle(.plain).padding(.horizontal, 15).frame(height: 60).allowsHitTesting(!busy && !retry)
    }

    private var message: String {
        if retry { return L("Couldn't save. Check free space and try again.") }
        if limited { return L("slot.limit") }
        if let achievement { return "★ " + L("slot.badge." + achievement.rawValue) }
        if let highlight, busy {
            return "\(highlight.cells.count) × " + L("slot.gem.\(highlight.symbol)")
        }
        if busy { return L("slot.rolling") }
        if !daily {
            if game.unread { return L("slot.pending") }
            if let last = game.gifts.last, date < last.date {
                return L("slot.after") + " " + last.date.label
            }
            return L("slot.tomorrow")
        }
        if game.charge == 6 { return L("slot.guarantee") }
        return L(game.spun && game.charge > 0 ? "slot.hold" : "slot.goal")
    }

    private func restore() {
        store.clock = Date()
        let saved = store.data.game
        limited = false
        positions = saved.board.stops.map(Double.init)
        highlight = !saved.available(SlotDay()) && saved.board.held.isEmpty && saved.spun ? saved.board.wins.first : nil
        if let gift = saved.pending, !retry { page = .gift(gift.id) }
    }

    private func hold(_ col: Int) {
        guard !busy, !retry, !game.unread else { return }
        var next = game
        limited = false
        if next.board.held.contains(col) { next.board.held.remove(col) }
        else if next.board.held.count < 2 { next.board.held.insert(col) }
        else { limited = true; return }
        highlight = nil
        if store.saveGame(next) { store.tick() }
    }

    private func start() {
        guard !busy, !retry, !game.unread else { return }
        let prior = game
        playDate = SlotDay()
        var next = prior
        next.spin(on: playDate)
        guard store.saveGame(next) else { return }
        before = prior
        highlight = nil
        limited = false
        spinID += 1
    }

    private func animate(_ prior: SlotGame) async throws {
        let result = store.data.game
        let free = positions.indices.filter { !prior.board.held.contains($0) }
        let first = reduced ? 0.06 : 0.64
        let step = reduced ? 0.045 : 0.145
        for (rank, col) in free.enumerated() {
            let count = Double(SlotBoard.strips[col].count)
            let end = (floor(positions[col] / count) + 2) * count + Double(result.board.stops[col])
            withAnimation(reduced ? nil : .easeOut(duration: first + Double(rank) * step)) {
                positions[col] = end
            }
        }
        for rank in free.indices {
            try await Task.sleep(for: .seconds(rank == 0 ? first : step))
            store.tick()
        }
        let wins = result.board.wins
        if !wins.isEmpty { store.tick(true) }
        let newBadges = SlotBadge.allCases.filter {
            result.badges.contains($0) && !prior.badges.contains($0)
        }
        for win in wins {
            highlight = win
            try await Task.sleep(for: .seconds(0.65))
        }
        if let first = newBadges.first {
            achievement = first
            try await Task.sleep(for: .seconds(1.1))
            achievement = nil
        }
        if let gift = result.pending {
            if !reduced {
                withAnimation(.easeInOut(duration: 0.46)) { flying = true }
                try await Task.sleep(for: .seconds(0.5))
            }
            page = .gift(gift.id)
        }
        store.clock = Date()
        flying = false
        before = nil
    }
}

private struct SlotMachine: View {
    let width: CGFloat
    let positions: [Double]
    let held: Set<Int>
    let line: SlotLine?
    let touch: (Int) -> Void

    var body: some View {
        let cell = width * 0.164
        ZStack(alignment: .top) {
            // Join the two unscaled halves inside the straight side rails.
            VStack(spacing: 0) {
                Image("Frame").resizable().frame(width: width, height: width)
                    .frame(height: width * 0.46, alignment: .top).clipped()
                Image("Frame").resizable().frame(width: width, height: width)
                    .frame(height: width * 0.42, alignment: .bottom).clipped()
            }.shadow(color: Color.orchid.opacity(0.44), radius: 15)
            HStack(spacing: 0) {
                ForEach(0..<5, id: \.self) { col in
                    Button { touch(col) } label: {
                        column(col, cell)
                    }.buttonStyle(.plain)
                }
            }
            .overlay {
                if let line {
                    SlotTrace(cells: line.cells).allowsHitTesting(false)
                }
            }
            .offset(y: width * 0.271)
        }.frame(width: width, height: width * 0.88)
    }

    private func column(_ col: Int, _ cell: CGFloat) -> some View {
        ZStack {
            VStack(spacing: 0) {
                ForEach(0..<3, id: \.self) { row in
                    let active = line?.cells.contains(col * 3 + row) == true
                    RoundedRectangle(cornerRadius: 9)
                        .fill(RadialGradient(colors: [active ? Color.orange : .purple.opacity(0.58), Color.deep],
                                             center: .center, startRadius: 0, endRadius: cell * 0.7))
                        .overlay(RoundedRectangle(cornerRadius: 9)
                            .stroke(active ? Color.gold : Color.orchid.opacity(0.55), lineWidth: active ? 3 : 1))
                        .frame(width: cell, height: cell)
                }
            }
            ReelBand(icons: SlotBoard.strips[col], position: positions[col], width: cell, height: cell)
            if let line {
                VStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { row in
                        Color.deep.opacity(line.cells.contains(col * 3 + row) ? 0 : 0.66)
                            .frame(width: cell, height: cell)
                    }
                }
            }
            if held.contains(col) {
                RoundedRectangle(cornerRadius: 10).stroke(Color.gold, lineWidth: 2.5)
                    .shadow(color: .orange, radius: 4)
                    .overlay(alignment: .bottom) {
                        Image(uiImage: Art.locks[0]).resizable().scaledToFit()
                            .frame(width: 29, height: 29).offset(y: 14)
                    }
            }
        }.frame(width: cell, height: cell * 3).contentShape(Rectangle())
    }
}

struct SlotTrace: View {
    let cells: [Int]
    var body: some View {
        GeometryReader { geo in
            Path { p in
                for (i, cell) in cells.enumerated() {
                    let point = CGPoint(x: (CGFloat(cell / 3) + 0.5) * geo.size.width / 5,
                                        y: (CGFloat(cell % 3) + 0.5) * geo.size.height / 3)
                    if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
            }
            .stroke(.white, style: StrokeStyle(lineWidth: geo.size.width > 180 ? 3 : 1.7,
                                                lineCap: .round, lineJoin: .round))
            .shadow(color: .yellow, radius: 2).shadow(color: .orange, radius: 5)
        }
    }
}

struct ChargeView: View {
    let charge: Int
    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "bolt.fill").foregroundStyle(charge == 6 ? Color.white : Color.cyan)
            ForEach(0..<6, id: \.self) { i in
                Capsule().fill((i < charge ? Color.cyan : Color.panel).gradient)
                    .overlay(Capsule().stroke(Color.cyan.opacity(0.55)))
                    .frame(width: 24, height: 9)
                    .shadow(color: i < charge ? .cyan : .clear, radius: 5)
            }
        }.frame(height: 27)
    }
}

private struct SpinPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.91 : 1)
            .brightness(configuration.isPressed ? 0.15 : 0)
    }
}

private struct SpinDisc: View {
    let size: CGFloat
    let spinning: Bool
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [.white, .yellow, .orange, .brown, .yellow],
                                         startPoint: .top, endPoint: .bottom))
                .shadow(color: .orange.opacity(0.6), radius: 12, y: 4)
            Circle().fill(LinearGradient(colors: [.white, Color.gold, .orange],
                                         startPoint: .top, endPoint: .bottom))
                .overlay(Circle().stroke(.brown.opacity(0.7), lineWidth: 3))
                .overlay(Circle().stroke(.yellow, lineWidth: 1).padding(2)).padding(size * 0.065)
            VStack(spacing: 0) {
                Image(systemName: "arrow.clockwise").font(.system(size: size * 0.29, weight: .heavy))
                Text(L("Spin")).font(.system(size: size * 0.21, weight: .black, design: .rounded))
            }.foregroundStyle(Color.deep).shadow(color: .white.opacity(0.6), radius: 1, y: 1)
        }.frame(width: size, height: size).opacity(spinning ? 0.7 : 1)
    }
}
