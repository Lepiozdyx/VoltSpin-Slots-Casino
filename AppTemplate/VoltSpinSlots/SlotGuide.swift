import SwiftUI

struct SlotGuide: View {
    var body: some View {
        Feed {
            ForEach(1...6, id: \.self) { section in
                VStack(alignment: .leading, spacing: 13) {
                    Text(L("slot.help.title.\(section)")).font(.title3.bold()).foregroundStyle(Color.gold)
                    illustration(section).frame(maxWidth: .infinity)
                    Text(L("slot.help.body.\(section)"))
                }.frame(maxWidth: .infinity, alignment: .leading).plate()
            }
        }
    }

    @ViewBuilder private func illustration(_ index: Int) -> some View {
        switch index {
        case 1: HStack { Gem(11, 55); Image(systemName: "plus"); Image(systemName: "puzzlepiece.fill").font(.title) }
        case 2:
            VStack(spacing: 14) {
                HStack {
                    example([4, 7, 10])
                    example([3, 7, 9])
                    example([1, 4, 10], gap: true)
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 9) {
                    ForEach(SlotBoard.paths, id: \.self) { path in diagram(path) }
                }
            }
        case 3:
            HStack {
                ForEach(0..<5, id: \.self) { i in
                    VStack {
                        Gem([7, 6, 6, 11, 4][i], 39)
                        Image(uiImage: Art.locks[(i == 1 || i == 2) ? 0 : 1])
                            .resizable().scaledToFit().frame(width: 25)
                    }
                }
            }
        case 4:
            VStack {
                ChargeView(charge: 6)
                HStack { Gem(5, 46); Gem(11, 46) }
            }
        case 5:
            HStack {
                NeonCalendar(opened: 0, current: true, mini: true).frame(width: 90, height: 54)
                Image(systemName: "arrow.right")
                Image("FrameNeon").resizable().scaledToFit().frame(width: 66)
            }
        default:
            HStack(spacing: 20) {
                Image(systemName: "infinity")
                Image(systemName: "rectangle.stack.fill")
                Image(systemName: "trophy.fill")
            }.font(.title).foregroundStyle(Color.gold)
        }
    }
    private func example(_ cells: [Int], gap: Bool = false) -> some View {
        VStack {
            diagram(cells, gems: true, gap: gap)
            Image(systemName: gap ? "xmark.circle.fill" : "checkmark.circle.fill")
                .foregroundStyle(gap ? Color.red : Color.mint)
        }
    }
    private func diagram(_ cells: [Int], gems: Bool = false, gap: Bool = false) -> some View {
        GeometryReader { geo in
            let unit = geo.size.width / 5
            let cellSize = max(0, unit - 1)
            ZStack {
                ForEach(0..<15, id: \.self) { i in
                    let hit = cells.contains(i)
                    RoundedRectangle(cornerRadius: 3)
                        .fill(hit ? Color.orange.opacity(0.6) : Color.purple.opacity(0.46))
                        .frame(width: cellSize, height: cellSize)
                        .overlay { if hit && gems { Gem(0, cellSize) } }
                        .position(x: unit * (CGFloat(i / 3) + 0.5), y: unit * (CGFloat(i % 3) + 0.5))
                }
                if !gap { SlotTrace(cells: cells) }
            }
        }.aspectRatio(5.0 / 3, contentMode: .fit)
    }
}
