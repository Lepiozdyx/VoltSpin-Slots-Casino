import SwiftUI

struct NeonOptions: View {
    @EnvironmentObject private var store: Store
    @Binding var v: Vault
    @State private var sample = 0
    var body: some View {
        let game = store.data.game
        let count = game.gifts.count
        if !game.seals.isEmpty || count >= 7 {
            Text("Neon Dreams").sectionHeading()
            if !game.seals.isEmpty {
                Strip {
                    Button { v.sealGem = nil } label: {
                        Image(systemName: "nosign").pill(v.sealGem == nil)
                    }
                    ForEach(game.seals, id: \.self) { gem in
                        Button { v.sealGem = gem } label: {
                            Gem(gem, 29).pill(v.sealGem == gem)
                        }
                    }
                }.buttonStyle(.plain)
            }
            VStack(spacing: 12) {
                if count >= 7 {
                    Toggle(L("slot.burst"), isOn: Binding(get: { v.starBurst == true }, set: {
                        v.starBurst = $0
                        sample += 1
                    }))
                    if v.starBurst == true {
                        StarBurst().id(sample).frame(height: 64).onTapGesture { sample += 1 }
                    }
                }
                if count >= 10 {
                    Toggle(L("slot.ink"), isOn: Binding(get: { v.neonInk == true }, set: { v.neonInk = $0 }))
                    if v.neonInk == true {
                        Text(v.note.isEmpty ? v.title : v.note).lineLimit(3).neonLetter(true)
                    }
                }
                if count >= 15 {
                    Toggle(L("slot.city"), isOn: Binding(get: { v.cityLights == true }, set: { v.cityLights = $0 }))
                }
            }.tint(Color.orchid)
        }
    }
}

struct StarBurst: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var start = false
    var body: some View {
        GeometryReader { geo in
            ForEach(0..<12, id: \.self) { i in
                let angle = Double(i) * .pi / 6
                let radius = start ? 0.42 : 0.07
                Image(systemName: "sparkle").font(.title2)
                    .foregroundStyle(i % 2 == 0 ? Color.gold : .white).shadow(color: .pink, radius: 4)
                    .position(x: geo.size.width * (0.5 + cos(angle) * radius),
                              y: geo.size.height * (0.5 + sin(angle) * radius))
            }
        }.onAppear {
            withAnimation(reduced ? nil : .easeOut(duration: 0.6)) { start = true }
        }
    }
}

struct NeonLights: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var glow = false
    var body: some View {
        GeometryReader { geo in
            Image("NeonDreams").resizable().scaledToFill()
                .frame(width: geo.size.width, height: geo.size.height)
                .scaleEffect(glow ? 1.12 : 1).brightness(glow ? 0.1 : -0.18)
                .clipShape(RoundedRectangle(cornerRadius: 23))
        }.onAppear {
            if !reduced { withAnimation(.easeInOut(duration: 4).repeatForever()) { glow = true } }
        }
    }
}

extension View {
    func neonDecor(_ v: Vault) -> some View {
        background {
            if v.cityLights == true { NeonLights().padding(-6) }
        }.overlay(alignment: .bottomTrailing) {
            if let gem = v.sealGem, Art.gems.indices.contains(gem) {
                Gem(gem, 32).padding(3).background(Color.panel, in: Circle())
                    .overlay(Circle().stroke(Color.gold, lineWidth: 1.5))
                    .shadow(color: .purple, radius: 4)
            }
        }
    }

    @ViewBuilder func neonLetter(_ active: Bool) -> some View {
        if active {
            self.font(.system(.body, design: .serif).italic())
                .padding(16).foregroundStyle(.white)
                .background(LinearGradient(colors: [.indigo, .purple.opacity(0.48), Color.deep],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 16))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.cyan.opacity(0.65)))
        } else { self }
    }
}
