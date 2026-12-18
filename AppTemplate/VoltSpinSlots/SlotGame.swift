import Foundation

// Civil dates survive time-zone changes without reinterpreting an old win.
struct SlotDay: Codable, Comparable, Identifiable {
    let id: Int
    init(_ date: Date = Date()) {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        id = (parts.year ?? 0) * 10000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }
    static func < (a: Self, b: Self) -> Bool { a.id < b.id }
    var label: String {
        let components = DateComponents(year: id / 10000, month: id / 100 % 100, day: id % 100, hour: 12)
        return Calendar(identifier: .gregorian).date(from: components)?
            .formatted(date: .abbreviated, time: .omitted) ?? String(id)
    }
}

struct SlotLine {
    let symbol: Int
    let cells: [Int] // column * 3 + row
}

struct SlotBoard: Codable {
    // One of each symbol on each circular strip. Index is the middle stop.
    static let strips = [
        [0, 6, 5, 7, 11, 2, 4, 8], [6, 11, 0, 8, 7, 4, 2, 5],
        [7, 5, 11, 6, 2, 0, 8, 4], [8, 0, 4, 7, 6, 5, 2, 11], [5, 7, 2, 8, 11, 4, 0, 6],
    ]
    static let paths = ["11111", "22222", "33333", "32123", "12321", "21232", "23212", "12121", "32323"]
        .map { path in path.enumerated().map { $0.offset * 3 + ($0.element.wholeNumberValue ?? 1) - 1 } }

    var stops = [1, 2, 1, 3, 4]
    var held = Set<Int>()

    func symbol(_ cell: Int) -> Int {
        let col = cell / 3
        let strip = Self.strips[col]
        return strip[(stops[col] + cell % 3 - 1 + strip.count) % strip.count]
    }

    var wins: [SlotLine] {
        var results = [SlotLine]()
        for path in Self.paths {
            var start = 0
            while start <= 2 {
                let gem = symbol(path[start])
                var end = start + 1
                while end < path.count && symbol(path[end]) == gem { end += 1 }
                // Two disjoint triples cannot fit along a five-cell path.
                if end - start >= 3 {
                    let cells = Array(path[start..<end])
                    if !results.contains(where: { $0.cells == cells }) {
                        results.append(SlotLine(symbol: gem, cells: cells))
                    }
                    break
                }
                start = end
            }
        }
        // Paths can share their middle three cells. A longer run already covers that triple.
        return results.filter { line in
            !results.contains { other in
                other.cells.count > line.cells.count && line.cells.allSatisfy(other.cells.contains)
            }
        }
    }

    mutating func roll(guaranteed: Bool) {
        for i in stops.indices where !held.contains(i) {
            stops[i] = Int.random(in: Self.strips[i].indices)
        }
        guard guaranteed, wins.isEmpty else { return }
        let choices = (0...2).map { $0...($0 + 2) }.filter { held.intersection($0).count <= 1 }
        guard let triple = choices.randomElement() else { return }
        let anchor = triple.first(where: held.contains) ?? triple.lowerBound
        let row = Int.random(in: 0...2)
        let gem = symbol(anchor * 3 + row)
        for col in triple where !held.contains(col) {
            let strip = Self.strips[col]
            if let i = strip.firstIndex(of: gem) {
                stops[col] = (i + 1 - row + strip.count) % strip.count
            }
        }
    }
}

enum SlotBadge: String, Codable, CaseIterable {
    case cherry, royal, thunder, sky, house
    var gem: Int {
        switch self {
        case .cherry: 0
        case .royal: 6
        case .thunder: 5
        case .sky: 7
        case .house: 9
        }
    }
    func earned(_ lines: [SlotLine]) -> Bool {
        self == .house ? lines.count >= 3 : lines.contains { $0.symbol == gem && $0.cells.count == 5 }
    }
}

struct SlotGift: Codable, Identifiable {
    let date: SlotDay
    let run: Int
    let day: Int
    let length: Int
    let bolt: Bool
    let pick: Bool
    var choice: Int?
    var favorite = false
    var id: Int { date.id }
    var required: Bool { day == 15 || (run == 1 && [4, 5, 7, 10, 13].contains(day)) }
    var extraSeal: Int? { required && pick ? choice.map { [6, 7, 11][$0] } : nil }
    var postcard: Bool {
        [1, 6, 11, 14].contains(day) || (run > 1 && [4, 5, 7, 10, 13, 15].contains(day))
    }
    var variant: Int { required ? 0 : choice ?? 0 }
}

struct SlotGame: Codable {
    var season = "Neon Dreams"
    var board = SlotBoard()
    var charge = 0
    var gifts = [SlotGift]()
    var badges = Set<SlotBadge>()
    var unread = false
    var spun = false
    // Validate persisted indices before using them to address strips and reward variants.
    var valid: Bool {
        guard board.stops.count == SlotBoard.strips.count,
              board.stops.indices.allSatisfy({ SlotBoard.strips[$0].indices.contains(board.stops[$0]) }),
              board.held.count <= 2, board.held.isSubset(of: board.stops.indices),
              (0...6).contains(charge), !unread || !gifts.isEmpty else { return false }
        return gifts.enumerated().allSatisfy { index, gift in
            gift.run == index / 15 + 1 && gift.day == index % 15 + 1
                && (index == 0 || gifts[index - 1].date < gift.date)
                && (gift.choice.map { (0...2).contains($0) }
                    ?? (gift.pick && unread && index == gifts.count - 1))
        }
    }
    var pending: SlotGift? { unread ? gifts.last : nil }
    var seals: [Int] {
        var result = Set<Int>()
        for gift in gifts {
            if gift.bolt { result.insert(5) }
            if let seal = gift.extraSeal { result.insert(seal) }
            switch gift.day {
            case 4: result.insert(9)
            case 5: result.formUnion([0, 10, 8])
            case 13: result.insert(14)
            default: break
            }
        }
        return result.sorted()
    }

    func available(_ date: SlotDay) -> Bool {
        !unread && (gifts.last.map { $0.date < date } ?? true)
    }
    func run(_ date: SlotDay) -> Int {
        guard let last = gifts.last else { return 1 }
        return last.run + (last.day == 15 && available(date) ? 1 : 0)
    }
    func opened(_ date: SlotDay) -> Int {
        guard let last = gifts.last, last.run == run(date) else { return 0 }
        return last.day
    }
    func day(_ date: SlotDay) -> Int {
        opened(date) + (available(date) ? 1 : 0)
    }

    mutating func spin(on date: SlotDay) {
        guard !unread else { return }
        let daily = available(date)
        board.roll(guaranteed: daily && charge == 6)
        spun = true
        let wins = board.wins
        guard let length = wins.map({ $0.cells.count }).max() else {
            if daily { charge = min(6, charge + 1) }
            return
        }
        board.held.removeAll()
        badges.formUnion(SlotBadge.allCases.filter { $0.earned(wins) })
        guard daily else { return }
        let pick = wins.contains { $0.symbol == 11 }
        let gift = SlotGift(date: date, run: run(date), day: day(date), length: length,
                            bolt: wins.contains { $0.symbol == 5 }, pick: pick, choice: pick ? nil : 0)
        gifts.append(gift)
        charge = 0
        unread = true
    }
}
