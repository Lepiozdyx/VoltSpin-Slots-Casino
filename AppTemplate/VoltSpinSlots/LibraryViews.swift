import SwiftUI

struct VaultRow: View {
    let v: Vault
    @EnvironmentObject var store: Store
    var body: some View {
        Button {
            store.show(v)
        } label: {
            HStack(spacing: 13) {
                Gem(v.kind.gem, 42)
                VStack(alignment: .leading, spacing: 6) {
                    Text(v.title).font(.headline).lineLimit(2)
                    Text(v.isOpen ? v.status : v.kind.timed && !v.draft ? v.unlock.stamp : v.status).font(
                        .footnote
                    ).foregroundStyle(Color.soft)
                }
                Spacer()
                Image(systemName: v.icon).foregroundStyle(Color.gold)
            }.plate()
        }.buttonStyle(.plain)
    }
}

struct CollectionPage: View {
    @EnvironmentObject var store: Store
    @FocusState.Binding var searching: Bool
    @State var search = ""
    @State var filter = 0
    @State var kind: Kind?
    @State var sort = 0
    @State var deleting: Vault?
    @State var edit: Vault?
    @State var selected: Photo?
    var filtered: [Vault] {
        store.all.filter { v in
            guard
                (kind == nil || v.kind == kind)
                    && (search.isEmpty || v.title.localizedCaseInsensitiveContains(search))
            else { return false }
            switch filter {
            case 1: return v.favorite
            case 2: return v.locked
            case 3: return v.ready
            case 4: return v.isOpen
            case 5: return v.draft
            default: return true
            }
        }.sorted { a, b in
            switch sort {
            case 1: return a.title.localizedStandardCompare(b.title) == .orderedAscending
            case 2: return (a.opened ?? a.unlock) < (b.opened ?? b.unlock)
            default: return a.created > b.created
            }
        }
    }
    var body: some View {
        VStack(spacing: 10) {
            controls
            results
        }
        .navigationTitle(L("Collection"))
        .sheet(item: $edit) { Rename(v: $0) }
        .sheet(item: $selected) { PhotoView(photo: $0) }
        .alert(
            L("Delete this vault and its contents?"),
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
            presenting: deleting
        ) { v in
            Button(L("Delete"), role: .destructive) { store.change { $0.vaults.removeAll { $0.id == v.id } } }
            Button(L("Cancel"), role: .cancel) {}
        }
    }

    private var controls: some View {
        let filters = [L("All"), L("Favorites"), L("Locked"), L("Ready"), L("Opened"), L("Drafts")]
        return VStack(spacing: 10) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Color.soft)
                TextField(L("Search vaults"), text: $search)
                    .focused($searching)
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .submitLabel(.search)
                    .onSubmit { searching = false }
                if !search.isEmpty {
                    Button { search = "" } label: {
                        Image(systemName: "xmark.circle.fill").foregroundStyle(Color.soft)
                    }
                }
                Menu {
                    Picker(L("Type"), selection: $kind) {
                        Text(filters[0]).tag(nil as Kind?)
                        ForEach(Kind.allCases) { k in Text(k.title).tag(Optional(k)) }
                    }
                    Picker(L("Sort"), selection: $sort) {
                        Text(L("Newest")).tag(0)
                        Text(L("Name")).tag(1)
                        Text(L("Opening date")).tag(2)
                    }
                } label: {
                    Image(
                        systemName: kind == nil ? "slider.horizontal.3" : "line.3.horizontal.decrease.circle.fill")
                }
            }.plate()
            Strip {
                ForEach(filters.indices, id: \.self) { i in
                    Button {
                        filter = i
                    } label: {
                        Text(filters[i]).pill(filter == i)
                    }
                }
            }
            if let kind { Button(kind.title + " ×") { self.kind = nil } }
        }
        .padding(.horizontal, feedInset)
        .padding(.top, 6)
    }

    private var results: some View {
        let vaults = filtered
        let photos = filter == 1 && search.isEmpty && kind == nil ? store.memories.filter(\.star) : []
        return ScrollView {
            if vaults.isEmpty && photos.isEmpty {
                Blank(text: L("No matching vaults."))
                Button(L("Create vault")) { store.path.append(.types) }.buttonStyle(.bright)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), alignment: .top), count: 2), spacing: 13) {
                    ForEach(photos) { photo in
                        Button { selected = photo } label: {
                            Color.clear.aspectRatio(1, contentMode: .fit)
                                .overlay { Image(uiImage: store.photo(photo)).resizable().scaledToFill() }
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .contentShape(Rectangle())
                        }
                    }
                    ForEach(vaults) { v in card(v) }
                }.padding(.vertical, 4)
            }
        }
        .contentMargins(.horizontal, feedInset, for: .scrollContent)
        .contentMargins(.bottom, 12, for: .scrollContent)
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
    }

    func card(_ v: Vault) -> some View {
        VStack(spacing: 7) {
            HStack {
                FavoriteButton(vault: v)
                Spacer()
                if v.demo {
                    Text(L("EXAMPLE")).font(.caption2.bold()).foregroundStyle(Color.gold)
                        .lineLimit(1).minimumScaleFactor(0.7)
                    Spacer()
                }
                Menu {
                    actions(v)
                } label: {
                    Image(systemName: "ellipsis").frame(width: 31, height: 30)
                }
            }
            Button {
                store.show(v)
            } label: {
                VStack(spacing: 6) {
                    PreviewVault(v: v).padding(.bottom, 8)
                    Text(v.title).lineLimit(1).font(.subheadline.bold())
                    Text(v.status).font(.caption).foregroundStyle(Color.soft).lineLimit(1).minimumScaleFactor(0.65)
                }
            }.buttonStyle(.plain)
        }.plate().contextMenu { actions(v) }
    }
    @ViewBuilder func actions(_ v: Vault) -> some View {
        Button(L("Name & style"), systemImage: "paintpalette") { edit = v }
        Button(L("Use as template"), systemImage: "square.on.square") { store.template(v) }
        Button(L("Delete"), systemImage: "trash", role: .destructive) { deleting = v }
    }
}

struct Timeline: View {
    @EnvironmentObject var store: Store
    @State var history = false
    @State var calendar = false
    @State private var day = Date()
    func event(_ v: Vault) -> Date { v.opened ?? v.unlock }
    var events: [Vault] {
        store.visible.filter { v in
            let eligible = history ? v.isOpen : (!v.isOpen && v.kind.timed)
            return eligible && (!calendar || Calendar.current.isDate(event(v), inSameDayAs: day))
        }.sorted { history ? event($0) > event($1) : event($0) < event($1) }
    }
    var body: some View {
        Feed {
            HStack {
                Picker("", selection: $history) {
                    Text(L("Upcoming")).tag(false)
                    Text(L("History")).tag(true)
                }.pickerStyle(.segmented)
                Button {
                    calendar.toggle()
                    if calendar, let first = store.visible.first(where: { history ? $0.isOpen : $0.locked }) {
                        day = event(first)
                    }
                } label: {
                    RoundIcon(calendar ? "list.bullet" : "calendar")
                }
            }
            if calendar {
                DatePicker("", selection: $day, displayedComponents: .date).datePickerStyle(.graphical).plate()
            }
            if events.isEmpty { Blank(gem: 12, text: L("No openings here yet.")) }
            ForEach(events) { v in
                HStack {
                    VStack {
                        Text(event(v).formatted(.dateTime.month())).font(.caption.bold())
                        Text(event(v).formatted(.dateTime.day())).font(.title.bold()).foregroundStyle(Color.gold)
                    }.frame(width: 46)
                    Capsule().fill(Color.orchid.gradient).frame(width: 2, height: 76)
                        .overlay(
                            Circle().fill(Color.gold).frame(width: 9, height: 9).shadow(color: .pink, radius: 4))
                    VaultRow(v: v)
                }
            }
            if history {
                let predictions = store.visible.filter { $0.kind == .prediction && !$0.demo }
                Text(L("Predictions")).sectionHeading()
                HStack {
                    ForEach(0..<3, id: \.self) { i in
                        VStack {
                            Text("\(predictions.filter { $0.verdict == i }.count)").font(.title.bold())
                                .foregroundStyle(Color.gold)
                            Text(verdicts[i]).font(.caption)
                        }.frame(maxWidth: .infinity)
                    }
                }.plate()
                Text(L("Unrated · ") + "\(predictions.filter { $0.verdict == nil }.count)").foregroundStyle(
                    Color.soft)
            }
        }.navigationTitle(L("Timeline"))
    }
}

struct SettingsPage: View {
    @EnvironmentObject var store: Store
    @State var remove = false
    func setting<T>(_ key: WritableKeyPath<Library, T>) -> Binding<T> {
        Binding(get: { store.data[keyPath: key] }, set: { value in store.change { $0[keyPath: key] = value } })
    }
    var body: some View {
        Feed {
            VStack(alignment: .leading, spacing: 15) {
                Toggle(L("Haptics"), isOn: setting(\.haptics))
                Toggle(
                    L("Opening reminders"),
                    isOn: Binding(
                        get: { store.data.reminders },
                        set: { active in
                            if active {
                                Task { await store.notificationAccess() }
                            } else {
                                store.change { $0.reminders = false }
                            }
                        }))
                if store.data.reminders {
                    Toggle(L("Also one day before"), isOn: setting(\.advance))
                    Text(L("Up to 60 upcoming reminders. Open Volt Spin to refresh.")).font(.footnote)
                }
                HStack {
                    Text(L("Default symbols"))
                    Spacer()
                    Picker("", selection: setting(\.pack)) {
                        ForEach(store.data.packs) { p in Text(p.title).tag(p) }
                    }.labelsHidden()
                }
            }.tint(Color.orchid).plate()
            Styles(finish: setting(\.finish))
            Text(L("Achievements")).sectionHeading()
            ForEach(Finish.allCases.filter { !$0.reward.isEmpty }) { f in
                HStack {
                    Gem(store.data.earned(f) ? 6 : 12, 38)
                    VStack(alignment: .leading) {
                        Text(f.title).bold()
                        Text(f.reward).font(.footnote).foregroundStyle(Color.soft)
                    }
                    Spacer()
                    Image(systemName: store.data.earned(f) ? "checkmark.circle.fill" : "lock.fill")
                        .foregroundStyle(Color.gold)
                }.plate()
            }
            DisclosureGroup(L("How to use Volt Spin")) {
                Text(
                    L(
                        "Tap the gold bolt to create a vault. Swipe the reels to set your code in the middle row. Hint can align the first two reels, one at a time. Set the last one yourself and tap Unlock. Find drafts and favorites in Collection."
                    )
                ).padding(.top, 8)
            }.plate()
            DisclosureGroup(L("Storage & privacy")) {
                Text(
                    L(
                        "Photos and notes stay in the app on this iPhone. No accounts, tracking or uploads. Only share items you choose. The reels are for fun. Do not store secrets. Removing the app removes its local data."
                    )
                ).padding(.vertical)
                Text(store.storage)
            }.plate()
            if store.all.contains(where: \.demo) {
                Button(L("Remove examples"), role: .destructive) { remove = true }
            }
        }.page(L("Settings"))
            .alert(L("Delete all example vaults and their changes?"), isPresented: $remove) {
                Button(L("Delete"), role: .destructive) { store.change { $0.vaults.removeAll { $0.demo } } }
                Button(L("Cancel"), role: .cancel) {}
            }
    }
}
