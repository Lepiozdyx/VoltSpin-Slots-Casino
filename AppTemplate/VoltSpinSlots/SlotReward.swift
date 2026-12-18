import SwiftUI

extension SlotGift {
    var title: String {
        if postcard && ![1, 6, 11, 14].contains(day) { return L("slot.encore") }
        return L("slot.title.\(day)")
    }
    var icon: Int {
        if postcard { return [13, 9, 8, 10, 7, 6][(day + variant + run - 2) % 6] }
        if day == 2 || day == 8 { return [7, 8, 6, 9, 10, 5][(day == 2 ? 0 : 3) + variant] }
        return [3: 15, 4: 9, 5: 10, 7: 5, 9: 15, 10: 13, 12: 13, 13: 14, 15: 6][day] ?? 11
    }
    var message: String {
        if run > 1 && postcard && ![1, 6, 11, 14].contains(day) {
            return L("slot.repeat.\((day + variant + run) % 6)")
        }
        return L("slot.text.\(day).\(variant)")
    }
}

struct SlotReward: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduced
    let index: Int
    let create: (Kind, String) -> Void
    @State private var sharing = false
    @State private var glowing = false
    @State private var revealed = false
    private var gift: SlotGift { store.data.game.gifts[index] }

    var body: some View {
        Feed {
            HStack {
                Text("Neon Dreams · \(L("slot.day")) \(gift.day)").bold()
                Spacer()
                Text(gift.date.label).font(.footnote).foregroundStyle(Color.soft)
            }
            if gift.choice == nil {
                choices
            } else {
                reward
            }
        }
        .onAppear {
            if !reduced && (gift.day == 14 || gift.length == 5) {
                withAnimation(.easeInOut(duration: 1.3).repeatForever()) { glowing = true }
            }
        }
        .onChange(of: gift.choice, initial: true) {
            if gift.choice != nil {
                withAnimation(reduced ? nil : .easeOut(duration: 0.65)) { revealed = true }
            }
        }
    }

    private var choices: some View {
        VStack(spacing: 14) {
            Gem(11, 82)
            Text(L(gift.required ? "slot.bonus.pick" : "slot.pick")).font(.title2.bold())
            if gift.required { Text(gift.title).foregroundStyle(Color.gold) }
            ForEach(0..<3, id: \.self) { choice in
                let option = candidate(choice)
                Button {
                    var game = store.data.game
                    guard game.gifts[index].choice == nil else { return }
                    game.gifts[index] = option
                    if store.saveGame(game) { store.tick(true) }
                } label: {
                    HStack(spacing: 14) {
                        Gem(option.extraSeal ?? option.icon, 45)
                        Text(gift.required ? L("slot.gem.\(option.extraSeal ?? 6)") : option.message)
                            .multilineTextAlignment(.leading)
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Color.gold)
                    }.plate()
                }.buttonStyle(.plain)
            }
        }
    }
    private func candidate(_ index: Int) -> SlotGift {
        var option = gift
        option.choice = index
        return option
    }

    @ViewBuilder private var reward: some View {
        VStack(spacing: 14) {
            if gift.postcard {
                NeonPostcard(gift: gift, glow: gift.day == 14 && glowing)
            } else {
                Gem(gift.icon, 76)
                Text(gift.title).font(.title2.bold()).foregroundStyle(Color.gold)
                Text(gift.message).font(.body.weight(.medium))
                    .neonLetter(gift.day == 10)
                if gift.day == 2 || gift.day == 8 {
                    let colors: [Color] = [.cyan, .pink, .yellow, .orange, .red, .purple]
                    HStack {
                        Circle().fill(colors[(gift.day == 2 ? 0 : 3) + gift.variant]).frame(width: 18, height: 18)
                        Text(L("slot.gem.\(gift.icon)") + " · " + L("slot.color.\(gift.icon)"))
                    }.font(.subheadline.bold())
                }
                if gift.day == 7 { StarBurst().frame(height: 85) }
                if gift.day == 5 || gift.day == 13 {
                    HStack {
                        ForEach(gift.day == 5 ? [0, 10, 8] : Pack.neon.icons, id: \.self) { Gem($0, 34) }
                    }
                }
                if gift.day == 15 {
                    Image("FrameNeon").resizable().scaledToFit().frame(width: 132)
                        .background(NeonLights().padding(-5))
                }
            }
            if gift.bolt || gift.extraSeal != nil {
                HStack {
                    if gift.bolt { Gem(5, 32) }
                    if let seal = gift.extraSeal { Gem(seal, 32) }
                    Text(L("slot.bonus")).font(.footnote.bold())
                }
            }
        }
        .frame(maxWidth: .infinity).multilineTextAlignment(.center).plate(gift.length >= 4)
        .overlay {
            if gift.length >= 4 {
                RoundedRectangle(cornerRadius: 21).inset(by: 4)
                    .stroke(AngularGradient(colors: [.orange, .white, .yellow, .orange], center: .center,
                                            angle: .degrees(gift.length == 5 && glowing ? 360 : 0)), lineWidth: 2)
                    .shadow(color: .orange, radius: gift.length == 5 && glowing ? 10 : 2)
            }
        }
        .scaleEffect(revealed || reduced ? 1 : 0.9)
        .opacity(revealed || reduced ? 1 : 0.35)
        actions
        if gift.day == 15 {
            Text(L("slot.complete")).font(.headline).foregroundStyle(Color.gold)
            NavigationLink(value: SlotPage.picture) { Text(L("slot.picture")) }.buttonStyle(.bright)
        }
        NeonCalendar(opened: revealed ? gift.day : gift.day - 1, current: false)
            .aspectRatio(gift.day == 15 ? NeonCalendar.pictureRatio : 2.1, contentMode: .fit)
            .padding(.horizontal, -feedInset)
    }

    @ViewBuilder private var actions: some View {
        if gift.postcard {
            HStack {
                Button {
                    var game = store.data.game
                    game.gifts[index].favorite.toggle()
                    store.saveGame(game)
                } label: {
                    RoundIcon(gift.favorite ? "heart.fill" : "heart")
                }
                Button(L("slot.export"), systemImage: "square.and.arrow.up") {
                    sharing = true
                }.buttonStyle(.bright)
            }
            .sheet(isPresented: $sharing) {
                let renderer = ImageRenderer(content: NeonPostcard(gift: gift, glow: false)
                    .frame(width: 348).environment(\.colorScheme, .dark))
                let image = postcardImage(renderer)
                Share(items: [image])
            }
        } else if [3, 9, 12].contains(gift.day) {
            Button(L(gift.day == 12 ? "Write a letter" : "slot.memory")) {
                create(gift.day == 12 ? .letter : .time, gift.message)
            }.buttonStyle(.bright)
        }
        if gift.required || gift.bolt || gift.extraSeal != nil {
            Text(L("slot.apply")).font(.footnote).foregroundStyle(Color.soft).multilineTextAlignment(.center)
        }
    }
    private func postcardImage<V: View>(_ renderer: ImageRenderer<V>) -> UIImage {
        renderer.scale = 3
        return renderer.uiImage ?? Art.gems[gift.icon]
    }
}

private struct NeonPostcard: View {
    let gift: SlotGift
    let glow: Bool
    var body: some View {
        VStack(spacing: 16) {
            HStack {
                Text("NEON DREAMS").tracking(2)
                Spacer()
                Text(gift.date.label)
            }.font(.caption.bold()).foregroundStyle(Color.gold)
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Image(systemName: "sparkle").font(.system(size: i % 2 == 0 ? 16 : 10))
                        .offset(y: glow ? -69 : -58).rotationEffect(.degrees(Double(i * 45) + (glow ? 22 : 0)))
                        .foregroundStyle(i % 2 == 0 ? Color.gold : .cyan)
                }
                Gem(gift.icon, 89).shadow(color: .pink, radius: glow ? 22 : 9)
            }.frame(height: 148)
            Text(gift.title).font(.system(.title2, design: .rounded).bold())
            Text(gift.message).font(.system(.body, design: .serif).italic()).multilineTextAlignment(.center)
            Text("Volt Spin").font(.caption.bold()).foregroundStyle(Color.gold)
        }.foregroundStyle(.white).padding(17)
        .background {
            GeometryReader { geo in
                Image("Aurora").resizable().scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height).clipped()
                    .overlay(LinearGradient(colors: [.purple.opacity(0.35), .clear, .indigo.opacity(0.5)],
                                            startPoint: .top, endPoint: .bottom))
            }
        }
    }
}
