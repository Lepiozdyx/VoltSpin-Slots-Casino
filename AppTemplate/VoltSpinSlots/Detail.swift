import SwiftUI

struct Detail: View {
    var id: UUID
    @EnvironmentObject var store: Store
    @State var early = false
    @State var warning = false
    @State var deleting = false
    @State var edit = false
    @State var handoff = false
    @Environment(\.dismiss) var dismiss
    var body: some View {
        Group {
            if let v = store.get(id) {
                Feed {
                    if v.title != v.kind.title {
                        Text(v.title).font(.title.bold()).multilineTextAlignment(.center)
                    }
                    if v.demo { Text(L("Example")).pill() }
                    if v.isOpen {
                        Contents(v: v)
                    } else if v.locked && !early {
                        PreviewVault(v: v).frame(maxWidth: 294)
                        Text(v.status).font(.title2.bold()).foregroundStyle(Color.gold)
                        Text(v.unlock.stamp)
                        Button(L("Open early")) { warning = true }.buttonStyle(.dim)
                    } else if v.kind == .surprise && v.pass && !handoff {
                        Gem(11, 125)
                        Text(L("Pass the phone")).font(.title.bold())
                        Text(v.recipient)
                        Button(L("I'm ready")) { handoff = true }.buttonStyle(.bright)
                    } else {
                        Unlock(v: v)
                    }
                }.page(v.kind.title)
                    .keyboardDismissButton()
                    .toolbar {
                        ToolbarItemGroup(placement: .topBarTrailing) {
                            FavoriteButton(vault: v)
                            Menu {
                                Button(L("Name & style"), systemImage: "paintpalette") { edit = true }
                                Button(L("Use as template"), systemImage: "square.on.square") {
                                    store.template(v)
                                }
                                Button(L("Delete"), systemImage: "trash", role: .destructive) {
                                    deleting = true
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                            }
                        }
                    }
                    .sheet(isPresented: $edit) { Rename(v: v) }
                    .alert(L("Open ahead of time?"), isPresented: $warning) {
                        Button(L("Continue")) { early = true }
                        Button(L("Wait"), role: .cancel) {}
                    } message: {
                        Text(L("Opening now ends the countdown for this vault."))
                    }
                    .alert(L("Delete this vault and its contents?"), isPresented: $deleting) {
                        Button(L("Delete"), role: .destructive) {
                            store.change { $0.vaults.removeAll { $0.id == id } }
                            if store.get(id) == nil { dismiss() }
                        }
                        Button(L("Cancel"), role: .cancel) {}
                    }
            } else {
                Color.deep.ignoresSafeArea()
            }
        }
    }
}

extension Store {
    func template(_ original: Vault, carry: Bool = false) {
        var v = Vault(
            kind: original.kind, name: original.name, finish: original.finish, pack: original.pack,
            code: original.code)
        v.sealGem = original.sealGem
        v.neonInk = original.neonInk
        v.starBurst = original.starBurst
        v.cityLights = original.cityLights
        if carry && original.isOpen {
            v.note =
                ([original.created.stamp, original.note] + original.replies.map { $0.date.stamp + "\n" + $0.note })
                .joined(separator: "\n\n") + "\n\n"
            v.photos = original.photos
            v.prompt = original.prompt
        }
        editor = v
    }
}

struct Rename: View {
    @State var v: Vault
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Feed {
                TextField(L("Name"), text: $v.name).plate()
                PreviewVault(v: v).frame(maxWidth: 220)
                Styles(finish: $v.finish)
                NeonOptions(v: $v)
            }.floatingAction {
                Button(L("Save")) {
                    if store.get(v.id)?.name != v.name { v.renamed = true }
                    if store.put(v) { dismiss() }
                }
            }.page(L("Name & style")).keyboardDismissButton()
        }.errorNotice(store)
    }
}

struct Unlock: View {
    let v: Vault
    @EnvironmentObject var store: Store
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var code = [0, 5, 2]
    @State var tried = false
    @State var opening = false
    @State var turning = false
    @State var spin = 0
    private var nextHint: Int? {
        code.indices.dropLast().first { code[$0] != v.code[$0] }
    }

    var body: some View {
        if v.kind == .when { Text(v.prompt).foregroundStyle(Color.gold) }
        if v.pass { Text(v.recipient).font(.headline) }
        Cabinet(
            finish: v.finish, pack: v.pack, code: $code, touch: true, correct: tried ? v.code : nil, spin: spin,
            glow: true
        )
        .frame(maxWidth: 336)
        .neonDecor(v)
        .overlay { if v.starBurst == true && opening { StarBurst() } }
        .rotation3DEffect(.degrees(turning && !reduced ? -85 : 0), axis: (0, 1, 0), anchor: .leading)
        .opacity(turning ? 0.1 : 1).disabled(opening)
        VStack(spacing: 14) {
            if nextHint == nil && code != v.code {
                Text(L("Swipe the last reel, then tap Unlock.")).foregroundStyle(Color.gold)
            } else if tried {
                Text(code == v.code ? L("A perfect match!") : L("Keep the gold symbols. Try the others again."))
                    .foregroundStyle(Color.gold)
            } else {
                Text(L("Swipe the reels to match your combination."))
            }
            if v.hints.contains(where: { !$0.isEmpty }) {
                HStack {
                    ForEach(0..<3, id: \.self) { i in
                        Text(v.hints[i].isEmpty ? "?" : v.hints[i]).font(.footnote.bold()).frame(
                            maxWidth: .infinity
                        ).plate()
                    }
                }
            }
            Button {
                tried = true
                if code == v.code { open() } else { store.tick() }
            } label: {
                Label(L("Unlock"), systemImage: "bolt.fill")
            }.buttonStyle(.bright)
            HStack {
                Button {
                    guard let i = nextHint else { return }
                    code[i] = v.code[i]
                    tried = true
                    store.tick()
                } label: {
                    Label(L("Hint"), systemImage: "lightbulb").pill()
                }.disabled(nextHint == nil).opacity(nextHint == nil ? 0.45 : 1)
                Button {
                    reset()
                    spin += 1
                } label: {
                    Label(L("Reset"), systemImage: "arrow.counterclockwise").pill()
                }
            }
        }.multilineTextAlignment(.center).disabled(opening)
            .onAppear { reset() }
    }
    func reset() {
        code = v.code.map { item in v.pack.icons.filter { $0 != item }.randomElement() ?? item }
        tried = false
    }
    func open() {
        guard !opening, code == v.code else { return }
        store.tick(true)
        tried = true
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeIn(duration: reduced ? 0.1 : 0.45)) { turning = true }
            try? await Task.sleep(for: .milliseconds(reduced ? 120 : 480))
            guard var copy = store.get(v.id), !copy.isOpen else { return }
            copy.opened = Date()
            if copy.kind == .surprise && !copy.pass {
                copy.draw = (0..<(copy.lines.count + copy.photos.count)).randomElement()
            }
            if !store.put(copy) {
                opening = false
                turning = false
            }
        }
        opening = true
    }
}

struct Contents: View {
    let v: Vault
    @EnvironmentObject var store: Store
    @State var response = ""
    @State var selected: Photo?
    @State var adding = false
    @State var newPhotos: [Photo] = []
    @State var busy = false
    @State var share = false
    @State var boxSpin = false
    var shareItems: [Any] {
        var items: [Any] = visiblePhotos.map { store.photo($0, full: true) }
        if !note.isEmpty { items.insert(note, at: 0) }
        return items
    }
    var visiblePhotos: [Photo] {
        guard let draw = v.draw else { return v.photos }
        return v.photos.indices.contains(draw - v.lines.count) ? [v.photos[draw - v.lines.count]] : []
    }
    var note: String {
        guard let draw = v.draw else { return v.note }
        return v.lines.indices.contains(draw) ? v.lines[draw] : ""
    }
    var body: some View {
        VStack(spacing: 13) {
            if !v.mood.isEmpty { Text(v.mood).font(.largeTitle) }
            Text(L("Sealed · ") + v.created.stamp).font(.caption.bold()).foregroundStyle(Color.gold)
            if !v.prompt.isEmpty { Text(v.prompt).font(.headline).frame(maxWidth: .infinity, alignment: .leading) }
            if !note.isEmpty {
                Text(note).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
                    .neonLetter(v.neonInk == true)
            }
            if !visiblePhotos.isEmpty {
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible()), count: visiblePhotos.count == 1 ? 1 : 2)
                ) {
                    ForEach(visiblePhotos) { p in
                        Button {
                            selected = p
                        } label: {
                            Rectangle().fill(.clear).aspectRatio(1, contentMode: .fit)
                                .overlay(Image(uiImage: store.photo(p)).resizable().scaledToFill()).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                                .contentShape(Rectangle())
                        }.overlay(alignment: .topTrailing) {
                            Button {
                                var copy = v
                                if let i = copy.photos.firstIndex(where: { $0.id == p.id }) {
                                    copy.photos[i].star.toggle()
                                    store.put(copy)
                                }
                            } label: {
                                RoundIcon(p.star ? "heart.fill" : "heart").scaleEffect(0.77)
                            }
                        }
                    }
                }
            }
        }.frame(maxWidth: .infinity).plate()
            .sheet(item: $selected) { p in PhotoView(photo: p) }
            .sheet(isPresented: $share) { Share(items: shareItems) }
        if let draw = v.draw, v.lines.count + v.photos.count > 1 {
            Button(L("Another surprise")) {
                var copy = v
                copy.draw = (0..<(v.lines.count + v.photos.count)).filter { $0 != draw }.randomElement()
                store.put(copy)
                store.tick()
            }.buttonStyle(.dim)
        }
        if v.kind == .box {
            Button(L("Memory Spin")) { boxSpin = true }.buttonStyle(.bright)
                .navigationDestination(isPresented: $boxSpin) {
                    Activity(mode: .memory, boxPhotos: v.photos)
                }
            if !adding {
                Button(L("Add photos")) { adding = true }
            } else {
                PhotoInput(photos: $newPhotos, busy: $busy)
                Button(L("Save photos")) {
                    var copy = v
                    copy.photos += newPhotos
                    if store.put(copy) {
                        newPhotos = []
                        adding = false
                    }
                }.disabled(newPhotos.isEmpty || busy)
            }
        }
        if v.kind == .prediction {
            Text(L("Did it come true?")).sectionHeading()
            HStack {
                ForEach(0..<3, id: \.self) { i in
                    Button {
                        var copy = v
                        copy.verdict = i
                        store.put(copy)
                    } label: {
                        Text(verdicts[i]).pill(v.verdict == i)
                    }
                }
            }
        }
        ForEach(v.replies) { reply in
            VStack(alignment: .leading, spacing: 10) {
                Text(reply.date.stamp).font(.caption).foregroundStyle(Color.gold)
                Text(reply.note)
            }.frame(maxWidth: .infinity, alignment: .leading).plate()
        }
        HStack {
            TextField(L("Write a reply…"), text: $response, axis: .vertical)
            Button {
                var copy = v
                copy.replies.append(.init(note: response))
                if store.put(copy) { response = "" }
            } label: {
                RoundIcon("arrow.up")
            }.disabled(response.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }.plate()
        Button {
            store.template(v, carry: true)
        } label: {
            Label(L("Seal a new copy"), systemImage: "lock.fill")
        }.buttonStyle(.dim)
        Button {
            share = true
        } label: {
            Label(L("Share"), systemImage: "square.and.arrow.up")
        }
    }
}
var verdicts: [String] { [L("Yes"), L("Partly"), "No"] }
struct PhotoView: View {
    let photo: Photo
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Image(uiImage: store.photo(photo, full: true)).resizable().scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .page(photo.date.stamp)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button { dismiss() } label: { Image(systemName: "xmark") }
                    }
                    ToolbarItem(placement: .topBarTrailing) {
                        ShareLink(
                            item: Image(uiImage: store.photo(photo, full: true)),
                            preview: SharePreview("Volt Spin", image: Image(uiImage: store.photo(photo))))
                    }
                }
        }
    }
}
struct Share: UIViewControllerRepresentable {
    var items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
