import Combine
import SwiftUI
import UserNotifications

final class ReminderLink: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, ObservableObject {
    @Published var pending: UUID?
    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse
    ) async {
        if let text = response.notification.request.content.userInfo["vault"] as? String {
            await MainActor.run { pending = UUID(uuidString: text) }
        }
    }
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter, willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions { [.banner] }
}

struct ContentView: View {
    @StateObject var store = Store()
    @FocusState private var searching: Bool
    @State private var movingForward = true
    @Environment(\.accessibilityReduceMotion) private var reduced
    @EnvironmentObject var link: ReminderLink
    @Environment(\.scenePhase) var phase
    var body: some View {
        Group {
            if store.blocked {
                Blank(
                    text: L("Your library couldn't be read. The original files were kept. Try reopening the app.")
                ).padding()
            } else if !store.data.onboarded {
                NavigationStack { Welcome() }
            } else {
                ZStack {
                    NavigationStack(path: $store.path) {
                        Group {
                            switch store.tab {
                            case 1: CollectionPage(searching: $searching)
                            case 3: Playroom()
                            case 4: Timeline()
                            default: Home()
                            }
                        }
                        .background(Sky())
                        .keyboardDismissButton()
                        .navigationBarTitleDisplayMode(.large)
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button(L("Settings"), systemImage: "gearshape.fill") {
                                    store.path.append(.settings)
                                }
                            }
                        }
                        .navigationDestination(for: Route.self) { route in
                            switch route {
                            case .detail(let id): Detail(id: id)
                            case .settings: SettingsPage()
                            case .slot: SlotScreen()
                            case .types: TypePicker()
                            case .play(let mode): Activity(mode: mode)
                            }
                        }
                    }
                    .id(store.tab)
                    .transition(tabTransition)
                }
                .background(Color.deep.ignoresSafeArea())
                .safeAreaInset(edge: .bottom, spacing: 6) {
                    if store.path.isEmpty && !searching { Dock(select: selectTab) }
                }
            }
        }
        .fullScreenCover(item: $store.editor) { vault in
            Editor(v: vault).errorNotice(store)
        }
        .errorNotice(store, active: store.editor == nil)
        .environmentObject(store)
        .preferredColorScheme(.dark)
        .fontDesign(.rounded)
        .tint(Color.gold)
        .onChange(of: phase, initial: true) {
            if phase == .active {
                store.clock = Date()
                store.schedule()
            }
        }
        .onReceive(Timer.publish(every: 12, on: .main, in: .common).autoconnect()) { time in
            if phase == .active { store.clock = time }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
            store.clock = Date()
        }
        .onChange(of: link.pending, initial: true) { openPending() }
        .onChange(of: store.editor?.id) { openPending() }
    }

    private var tabTransition: AnyTransition {
        if reduced { return .opacity }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: movingForward ? 24 : -24)),
            removal: .opacity)
    }

    private func selectTab(_ index: Int) {
        guard store.tab != index else { return }
        withAnimation(.easeInOut(duration: reduced ? 0.15 : 0.26)) {
            movingForward = index > store.tab
            store.tab = index
        }
    }

    func openPending() {
        if let id = link.pending, store.editor == nil, store.get(id) != nil {
            store.path = [.detail(id)]
            link.pending = nil
        }
    }
}

extension View {
    func errorNotice(_ store: Store, active: Bool = true) -> some View {
        alert(
            "Volt Spin",
            isPresented: Binding(get: { active && store.issue != nil }, set: { if !$0 { store.issue = nil } })
        ) {
            Button("OK") { store.issue = nil }
        } message: {
            Text(store.issue ?? "")
        }
    }
}
struct Welcome: View {
    @EnvironmentObject var store: Store
    @State private var code = [5, 4, 5]
    @State private var opened = false
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        GeometryReader { g in
            ScrollView {
                VStack(spacing: 18) {
                    Spacer(minLength: 6)
                    Logo()
                    if !opened {
                        let cabinetWidth = min(g.size.width - 42, max(250, g.size.height * 0.49))
                        Text(L("Swipe the middle reel up to line up three lightning bolts."))
                            .foregroundStyle(Color.soft).frame(maxWidth: 312)
                        Cabinet(
                            finish: .volt, pack: .classic, code: $code, touch: true, correct: [5, 5, 5],
                            glow: true, onlyMiddle: true
                        )
                        .frame(width: cabinetWidth.isFinite ? max(0, cabinetWidth) : 0)
                        Button {
                            if code[1] == 5 {
                                reveal()
                            } else {
                                code[1] = 5
                                store.tick()
                            }
                        } label: {
                            Label(code[1] == 5 ? L("Open vault") : L("Align bolts"), systemImage: "bolt.fill")
                        }.buttonStyle(.bright)
                    } else {
                        Gem(13, 112)
                        Text(L("What made you smile today? Seal it in a vault and read it again tomorrow."))
                            .foregroundStyle(Color.soft)
                        Button(L("Write to myself")) { finish(true) }.buttonStyle(.bright)
                        Button(L("Explore examples")) { finish(false) }.buttonStyle(.dim)
                    }
                    Text("* " + L("Includes three removable examples."))
                        .font(.footnote).foregroundStyle(Color.soft.opacity(0.9))
                    Spacer(minLength: 6)
                }.multilineTextAlignment(.center).padding(22).frame(minHeight: g.size.height)
            }
        }
        .page("")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(L("Skip")) { finish(false) }
            }
        }
    }
    func reveal() {
        store.tick(true)
        withAnimation(reduced ? nil : .easeInOut(duration: 0.48)) { opened = true }
    }
    func finish(_ write: Bool) {
        store.change { $0.onboarded = true }
        if write { store.create(.letter, prompt: L("What made you smile today?")) }
    }
}
struct Dock: View {
    @EnvironmentObject var store: Store
    let select: (Int) -> Void
    var body: some View {
        let tabs = [
            ("DockHome", L("Home")), ("DockCollection", L("Collection")), ("", ""),
            ("DockPlay", L("Play")), ("DockTimeline", L("Timeline")),
        ]
        HStack(spacing: 0) {
            ForEach(tabs.indices, id: \.self) { i in
                Button {
                    store.tick()
                    if i == 2 { store.path.append(.types) } else { select(i) }
                } label: {
                    if i == 2 {
                        Gem(5, 57).shadow(color: .orange.opacity(0.55), radius: 9).offset(y: -4)
                    } else {
                        let active = store.tab == i
                        VStack(spacing: 3) {
                            Image(tabs[i].0).resizable().scaledToFit()
                                .frame(width: 25, height: 25)
                                .foregroundStyle(LinearGradient(
                                    colors: active ? [.white, .gold, .orange] : [.white, .soft, .soft.opacity(0.78)],
                                    startPoint: .topLeading, endPoint: .bottomTrailing))
                                .shadow(color: active ? .orange.opacity(0.6) : .clear, radius: 5)
                            Text(tabs[i].1).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                                .foregroundStyle(active ? Color.gold : Color.soft)
                        }.frame(maxWidth: .infinity, minHeight: 52).contentShape(Rectangle())
                    }
                }.buttonStyle(.plain)
            }
        }.padding(.horizontal, 5).frame(height: 58)
            .background(Color.panel.gradient, in: Capsule()).overlay(Capsule().stroke(Color.orchid.opacity(0.6)))
            .shadow(color: .purple.opacity(0.35), radius: 10).padding(.horizontal, 12).padding(.bottom, 6)
    }
}

struct FavoriteButton: View {
    @EnvironmentObject var store: Store
    let vault: Vault

    var body: some View {
        Button {
            var copy = vault
            copy.favorite.toggle()
            store.put(copy)
        } label: {
            Image(systemName: vault.favorite ? "heart.fill" : "heart")
                .frame(minWidth: 31, minHeight: 30).contentShape(Rectangle())
        }
    }
}

struct Home: View {
    @EnvironmentObject var store: Store
    @State var filter = 0
    var vaults: [Vault] { store.visible.filter { filter == 0 || (filter == 1 ? $0.locked : $0.ready) } }
    var next: Vault? { store.visible.filter(\.locked).min { $0.unlock < $1.unlock } }
    var current: Vault? { vaults.first { $0.id == store.selected } ?? vaults.first }
    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width * 0.79, max(236, geo.size.height * 0.46))
            ScrollView {
                VStack(spacing: 13) {
                    HStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { i in
                            Button {
                                filter = i
                                store.selected = vaults.first?.id
                            } label: {
                                Text([L("All vaults"), L("Locked"), L("Ready")][i]).pill(filter == i)
                            }
                        }
                    }.buttonStyle(.plain)
                    if let v = current {
                        ScrollView(.horizontal) {
                            LazyHStack(spacing: 5) {
                                ForEach(vaults) { item in
                                    Button {
                                        store.show(item)
                                    } label: {
                                        PreviewVault(v: item).frame(width: width)
                                    }.buttonStyle(.plain)
                                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                            content.scaleEffect(phase.isIdentity ? 1 : 0.9).opacity(
                                                phase.isIdentity ? 1 : 0.64)
                                        }
                                }
                            }.scrollTargetLayout()
                        }.scrollIndicators(.hidden).scrollTargetBehavior(.viewAligned)
                            .scrollClipDisabled()
                            .contentMargins(.horizontal, (geo.size.width - width) / 2, for: .scrollContent)
                            .scrollPosition(id: $store.selected, anchor: .center)
                            .frame(height: width + 6)
                        HStack(spacing: 6) {
                            if vaults.count < 10 {
                                ForEach(vaults) { w in
                                    Capsule().fill(w.id == v.id ? Color.gold : Color.soft.opacity(0.4))
                                        .frame(width: w.id == v.id ? 17 : 6, height: 6)
                                }
                            } else {
                                Text("\((vaults.firstIndex { $0.id == v.id } ?? 0)+1) / \(vaults.count)").font(
                                    .caption)
                            }
                        }
                        VStack(spacing: 5) {
                            Text(v.title).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.66)
                            Text((v.demo ? L("Example · ") : "") + v.status).font(.subheadline.weight(.semibold))
                                .foregroundStyle(v.ready ? Color.gold : Color.soft)
                        }.padding(.horizontal)
                        Button {
                            store.show(v)
                        } label: {
                            Label(v.ready ? L("Unlock vault") : L("View vault"), systemImage: v.icon)
                        }.buttonStyle(.bright).padding(.horizontal, 38)
                    } else {
                        Blank(text: filter == 0 ? L("Seal your first memory.") : L("No vaults in this view."))
                        Button(L("Create vault")) { store.path.append(.types) }.buttonStyle(.bright).padding(
                            .horizontal, 22)
                    }
                    if let next, next.id != current?.id {
                        Button {
                            store.show(next)
                        } label: {
                            HStack {
                                Gem(next.kind.gem, 43)
                                VStack(alignment: .leading) {
                                    Text(L("UP NEXT")).font(.caption2.bold()).tracking(1.4).foregroundStyle(
                                        Color.soft)
                                    Text(next.title).font(.subheadline.bold()).lineLimit(1)
                                }
                                Spacer()
                                Text(next.unlock.formatted(.dateTime.month().day())).font(.subheadline.bold())
                                    .foregroundStyle(Color.gold)
                                Image(systemName: "chevron.right").font(.caption)
                            }.plate()
                        }.buttonStyle(.plain).padding(.horizontal, 18).padding(.top, 5)
                    }
                }.padding(.vertical, 10)
            }.scrollIndicators(.hidden)
                .onChange(of: store.editor?.id) {
                    if store.editor == nil { filter = 0 }
                }
        }
        .navigationTitle("Volt Spin")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let current { FavoriteButton(vault: current) }
            }
        }
    }
}
