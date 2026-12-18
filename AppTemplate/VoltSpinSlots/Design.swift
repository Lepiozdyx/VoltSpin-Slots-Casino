import SwiftUI

enum Art {
    // The sprites on the 1254 × 1254 sheet are staggered, especially in the last row.
    static let gems: [UIImage] = {
        let bounds: [(Int, Int, Int, Int)] = [
            (22, 16, 290, 296), (330, 30, 294, 282), (647, 21, 270, 295), (932, 32, 310, 284),
            (9, 321, 314, 294), (329, 321, 282, 297), (619, 321, 315, 294), (940, 341, 308, 265),
            (9, 631, 303, 275), (313, 625, 298, 285), (611, 622, 320, 283), (939, 610, 299, 304),
            (32, 909, 250, 320), (308, 947, 307, 240), (625, 907, 278, 314), (919, 918, 319, 303),
        ]
        let sheet = UIImage(named: "Gems")?.cgImage
        return bounds.map { x, y, width, height in
            let rect = CGRect(x: x, y: y, width: width, height: height)
            return sheet?.cropping(to: rect).map { UIImage(cgImage: $0) } ?? UIImage()
        }
    }()
    static let examples = slices("Summer", columns: 2, rows: 2)
    static let locks = slices("VaultLocks", columns: 2, rows: 1)

    private static func slices(_ name: String, columns: Int, rows: Int) -> [UIImage] {
        guard let source = UIImage(named: name)?.cgImage else {
            return Array(repeating: UIImage(), count: columns * rows)
        }
        let w = CGFloat(source.width) / CGFloat(columns)
        let h = CGFloat(source.height) / CGFloat(rows)
        return (0..<columns * rows).map { i in
            let rect = CGRect(x: CGFloat(i % columns) * w, y: CGFloat(i / columns) * h, width: w, height: h)
            return source.cropping(to: rect.integral).map { UIImage(cgImage: $0) } ?? UIImage()
        }
    }
}
extension Color {
    static let deep = Color(red: 0.055, green: 0.017, blue: 0.14)
    static let panel = Color(red: 0.155, green: 0.055, blue: 0.29)
    static let orchid = Color(red: 0.9, green: 0.32, blue: 1)
    static let soft = Color(red: 0.82, green: 0.74, blue: 0.96)
    static let gold = Color(red: 1, green: 0.82, blue: 0.26)
}
struct Gem: View {
    let number: Int
    var size: CGFloat
    init(_ n: Int, _ s: CGFloat) {
        number = n
        size = s
    }
    var body: some View {
        Image(uiImage: Art.gems[number]).resizable().scaledToFit().frame(width: size, height: size)
    }
}

struct Sky: View {
    var body: some View {
        GeometryReader { g in
            Image("Aurora").resizable().scaledToFill().frame(width: g.size.width, height: g.size.height).clipped()
                .overlay(
                    LinearGradient(
                        colors: [.purple.opacity(0.14), .clear, Color.deep.opacity(0.56)], startPoint: .top,
                        endPoint: .bottom))
        }.background(Color.deep).ignoresSafeArea().allowsHitTesting(false)
    }
}

struct Metallic: ButtonStyle {
    var primary = true
    func makeBody(configuration: Configuration) -> some View {
        let colors: [Color] =
            primary
            ? [.init(red: 1, green: 0.99, blue: 0.73), Color.gold, .orange]
            : [.purple.opacity(0.9), Color.panel, Color.deep]
        return configuration.label.font(.system(.headline, design: .rounded).weight(.heavy))
            .foregroundStyle(primary ? Color.deep : .white)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16).frame(maxWidth: .infinity, minHeight: 46)
            .background(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom), in: Capsule())
            .overlay(Capsule().stroke(primary ? .yellow : Color.orchid, lineWidth: 1.4))
            .shadow(color: primary ? .orange.opacity(0.45) : .purple.opacity(0.5), radius: 9, y: 3)
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}
extension ButtonStyle where Self == Metallic {
    static var bright: Metallic { Metallic() }
    static var dim: Metallic { Metallic(primary: false) }
}
struct RoundIcon: View {
    var symbol: String
    init(_ s: String) { symbol = s }
    var body: some View {
        Image(systemName: symbol).font(.headline).foregroundStyle(.white).frame(width: 42, height: 42)
            .background(Color.panel.gradient, in: Circle()).overlay(Circle().stroke(Color.orchid.opacity(0.55)))
    }
}
struct Logo: View {
    var body: some View {
        HStack(spacing: 6) {
            Gem(5, 36)
            Text("Volt Spin").font(.system(size: 26, weight: .black, design: .rounded).italic())
                .tracking(-1).lineLimit(1).minimumScaleFactor(0.66)
                .foregroundStyle(
                    LinearGradient(
                        colors: [.white, .white, Color.gold, .orange], startPoint: .top, endPoint: .bottom)
                )
                .shadow(color: .pink, radius: 5, y: 2)
        }
    }
}
extension View {
    func keyboardDismissButton() -> some View {
        toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button {
                    UIApplication.shared.sendAction(
                        #selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                } label: {
                    Label(L("Done"), systemImage: "keyboard.chevron.compact.down")
                        .labelStyle(.titleAndIcon).font(.body.bold())
                }
            }
        }
    }
    func plate(_ selected: Bool = false) -> some View {
        padding(15).background(
            LinearGradient(
                colors: [selected ? .purple.opacity(0.76) : Color.panel.opacity(0.97), Color.deep.opacity(0.96)],
                startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 21)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 21).stroke(
                selected ? Color.gold : Color.orchid.opacity(0.32), lineWidth: selected ? 1.6 : 1))
    }
    func pill(_ selected: Bool = false) -> some View {
        font(.subheadline.bold()).padding(.horizontal, 15).frame(minHeight: 38)
            .foregroundStyle(selected ? Color.deep : .white)
            .background((selected ? Color.gold : Color.panel).gradient, in: Capsule())
            .overlay(Capsule().stroke(selected ? .yellow : Color.orchid.opacity(0.44)))
    }
    func page(_ name: String) -> some View {
        navigationTitle(name).navigationBarTitleDisplayMode(.inline).background(Sky())
    }
    func floatingAction<Content: View>(@ViewBuilder _ action: () -> Content) -> some View {
        safeAreaInset(edge: .bottom, spacing: 4) {
            action().buttonStyle(.bright)
                .frame(maxWidth: 340)
                .padding(.horizontal, 24)
                .padding(.bottom, 6)
        }
    }
    func sectionHeading() -> some View {
        font(.system(.title3, design: .rounded).bold()).frame(maxWidth: .infinity, alignment: .leading)
    }
}
let feedInset: CGFloat = 19

struct Feed<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView {
            VStack(spacing: 18) { content() }.padding(.horizontal, feedInset).padding(.vertical, 12)
                .frame(maxWidth: .infinity)
        }.scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively)
    }
}

struct Strip<Content: View>: View {
    @ViewBuilder var content: () -> Content
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) { content() }.padding(.vertical, 2)
        }
        .contentMargins(.horizontal, feedInset, for: .scrollContent)
        .padding(.horizontal, -feedInset)
    }
}

struct ReelBand: View, Animatable {
    var icons: [Int]
    var position: Double
    var width: CGFloat
    var height: CGFloat
    var animatableData: Double {
        get { position }
        set { position = newValue }
    }
    var body: some View {
        let mid = Int(position.rounded())
        ZStack {
            ForEach((mid - 2)...(mid + 2), id: \.self) { item in
                let off = Double(item) - position
                let symbol = icons[(item % icons.count + icons.count) % icons.count]
                Gem(symbol, min(width * 0.91, height * 0.94))
                    .rotation3DEffect(.degrees(off * -17), axis: (1, 0, 0))
                    .offset(y: off * height)
            }
        }.frame(width: width, height: height * 3).clipped()
    }
}

struct Reel: View {
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) var reduced
    @Binding var icon: Int
    var icons: [Int]
    var w: CGFloat
    var h: CGFloat
    var spin: Int
    @State private var position = 0.0
    @GestureState(resetTransaction: Transaction(animation: .snappy(duration: 0.36))) private var offset = 0.0
    private var index: Int { icons.firstIndex(of: icon) ?? 0 }
    func settle(_ step: Int) {
        let i = ((index + step) % icons.count + icons.count) % icons.count
        icon = icons[i]
        withAnimation(reduced ? nil : .snappy(duration: 0.36)) { position += Double(step) }
        store.tick()
    }
    var body: some View {
        ReelBand(icons: icons, position: position + offset, width: w, height: h)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4)
                    .updating($offset) { value, state, _ in state = -value.translation.height / h }
                    .onEnded { value in
                        let distance = -value.translation.height / h
                        guard abs(distance) >= 0.18 else { return }
                        // A one-cell swipe must always stop on the adjacent symbol.
                        let acceleration = min(1, max(0, abs(distance) - 1.5))
                        let projected = -value.predictedEndTranslation.height / h
                        let momentum = min(2, max(-2, (projected - distance) * 0.25))
                        let step = Int((distance + acceleration * momentum).rounded())
                        settle(step == 0 ? (distance < 0 ? -1 : 1) : step)
                    }
            )
            .onTapGesture { point in settle(point.y < h ? -1 : 1) }
            .onAppear { position = Double(index) }
            .onChange(of: icons) { position = Double(index) }
            .onChange(of: icon) {
                if (Int(position) % icons.count + icons.count) % icons.count != index {
                    withAnimation(reduced ? nil : .snappy) { position = Double(index) }
                }
            }
            .onChange(of: spin) {
                let n = Double(icons.count)
                withAnimation(reduced ? nil : .easeOut(duration: 0.74)) {
                    position = (floor(position / n) + 2) * n + Double(index)
                }
            }
    }
}

private struct ElectricArc: View {
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var end = 0.0
    var body: some View {
        GeometryReader { g in
            Path { p in
                let points: [CGFloat] = [0, 2, -3, 12, -2, 1, -6, 0, 3, -3, 14, -7, 4, -1, 1, 0]
                for (i, y) in points.enumerated() {
                    let point = CGPoint(x: g.size.width * CGFloat(i) / 15, y: g.size.height * 0.575 + y)
                    if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
                }
            }.trim(from: max(0, end - 0.6), to: min(1, end))
                .stroke(.white, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                .shadow(color: .pink, radius: 2).shadow(color: Color.orchid, radius: 5)
        }.allowsHitTesting(false).onAppear {
            if !reduced { withAnimation(.easeInOut(duration: 0.52)) { end = 1.6 } }
        }
    }
}

struct Cabinet: View {
    var finish: Finish
    var pack: Pack
    @Binding var code: [Int]
    var touch = false
    var correct: [Int]?
    var spin = 0
    var glow = false
    var onlyMiddle = false
    var animated = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var pulsing = false
    var body: some View {
        GeometryReader { geo in
            let s = geo.size.width
            let w = s * 0.824 / 3
            let h = s * 0.61 / 3
            ZStack {
                Image(finish.frameAsset).resizable().frame(width: s, height: s)
                HStack(spacing: 0) {
                    ForEach(0..<3, id: \.self) { col in
                        let active = correct?[col] == code[col]
                        ZStack {
                            VStack(spacing: 0) {
                                ForEach(0..<3, id: \.self) { row in
                                    RoundedRectangle(cornerRadius: s * 0.03)
                                        .fill(
                                            RadialGradient(
                                                colors: [finish.tone.opacity(row == 1 ? 0.62 : 0.28), Color.deep],
                                                center: .center, startRadius: 0, endRadius: w * 0.6)
                                        )
                                        .overlay(
                                            RoundedRectangle(cornerRadius: s * 0.03).stroke(
                                                row == 1
                                                    ? active ? Color.gold : Color.orchid : .purple.opacity(0.65),
                                                lineWidth: max(0.5, s / 230))
                                        )
                                        .frame(width: w, height: h)
                                }
                            }
                            if (touch || animated) && (!onlyMiddle || col == 1) {
                                Reel(icon: $code[col], icons: pack.icons, w: w, h: h, spin: spin)
                                    .allowsHitTesting(touch)
                            } else {
                                ReelBand(
                                    icons: pack.icons, position: Double(pack.icons.firstIndex(of: code[col]) ?? 0),
                                    width: w, height: h)
                            }
                            if active {
                                RoundedRectangle(cornerRadius: s * 0.03).stroke(Color.gold, lineWidth: s * 0.009)
                                    .frame(width: w, height: h)
                                    .shadow(color: .yellow, radius: 6).allowsHitTesting(false)
                            }
                        }.frame(width: w, height: 3 * h)
                    }
                }.clipShape(RoundedRectangle(cornerRadius: s * 0.043))
                    .offset(y: s * 0.075)
                if correct == code { ElectricArc() }
            }
            .shadow(
                color: glow ? Color.orchid.opacity(pulsing ? 0.83 : 0.38) : finish.tone.opacity(0.38),
                radius: s * 0.045)
        }.aspectRatio(1, contentMode: .fit)
            .onAppear {
                if glow && !reduced {
                    withAnimation(.easeInOut(duration: 1.65).repeatForever()) { pulsing = true }
                }
            }
    }
}

struct PreviewVault: View {
    let v: Vault
    var body: some View {
        Cabinet(
            finish: v.finish, pack: v.pack,
            code: .constant(v.isOpen ? v.code : [v.pack.icons[0], v.pack.icons[5], v.pack.icons[2]]), glow: v.ready
        )
        .neonDecor(v)
        .overlay {
            if !v.draft {
                GeometryReader { geometry in
                    let side = geometry.size.width
                    let size = min(44, max(31, side * 0.21))
                    // Center the body of the lock, leaving room for the open shackle on the right.
                    let shift = v.isOpen ? size * 0.10 : 0
                    Group {
                        if v.ready {
                            Gem(5, size * 0.9)
                        } else {
                            Image(uiImage: Art.locks[v.isOpen ? 1 : 0])
                                .resizable().scaledToFit().frame(width: size, height: size)
                        }
                    }
                    .shadow(color: .black.opacity(0.9), radius: 2, y: 1)
                    .position(x: side / 2 + shift, y: side * 0.95)
                }
                .allowsHitTesting(false)
            }
        }
    }
}
struct Blank: View {
    var gem: Int = 5
    var text: String
    var body: some View {
        VStack(spacing: 15) {
            Gem(gem, 70)
            Text(text).multilineTextAlignment(.center).foregroundStyle(Color.soft)
        }.padding(.vertical, 26).frame(maxWidth: .infinity)
    }
}
