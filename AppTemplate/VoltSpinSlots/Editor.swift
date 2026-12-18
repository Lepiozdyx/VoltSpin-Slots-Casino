import AVFoundation
import PhotosUI
import SwiftUI

struct TypePicker: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Feed {
            ForEach(Kind.allCases) { kind in
                Button {
                    store.create(kind)
                } label: {
                    HStack(spacing: 15) {
                        Gem(kind.gem, 62)
                        VStack(alignment: .leading, spacing: 5) {
                            Text(kind.title).font(.headline)
                            Text(kind.detail).font(.subheadline).foregroundStyle(Color.soft)
                        }.frame(maxWidth: .infinity, alignment: .leading)
                        Image(systemName: "chevron.right").foregroundStyle(Color.gold)
                    }.plate()
                }.buttonStyle(.plain)
            }
        }.page(L("Create a vault"))
    }
}

struct Camera: UIViewControllerRepresentable {
    var receive: (UIImage) -> Void
    @Environment(\.dismiss) var dismiss
    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var camera: Camera
        init(_ camera: Camera) { self.camera = camera }
        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { camera.receive(image) }
            camera.dismiss()
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { camera.dismiss() }
    }
    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
}

struct PhotoInput: View {
    @EnvironmentObject var store: Store
    @Binding var photos: [Photo]
    @Binding var busy: Bool
    @State var picker = [PhotosPickerItem]()
    @State var camera = false
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                PhotosPicker(selection: $picker, maxSelectionCount: 12, matching: .images) {
                    Label(L("Add photos"), systemImage: "photo.on.rectangle.angled").pill()
                }
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button {
                        Task {
                            if await AVCaptureDevice.requestAccess(for: .video) {
                                camera = true
                            } else {
                                store.failure(L("Allow camera access in Settings or use the photo picker."))
                            }
                        }
                    } label: {
                        RoundIcon("camera.fill")
                    }
                }
                if busy { ProgressView() }
            }.disabled(busy)
            if !photos.isEmpty {
                Strip {
                    ForEach(photos) { p in
                        Image(uiImage: store.photo(p)).resizable().scaledToFill().frame(width: 96, height: 96)
                            .clipShape(RoundedRectangle(cornerRadius: 15))
                            .overlay(alignment: .topTrailing) {
                                Button {
                                    photos.removeAll { $0.id == p.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill").symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, .black.opacity(0.8)).font(.title3).padding(6)
                                }
                            }
                    }
                }
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
            .fullScreenCover(isPresented: $camera) { Camera { add($0) }.ignoresSafeArea() }
            .onChange(of: picker) {
                guard !picker.isEmpty else { return }
                let selected = picker
                busy = true
                Task {
                    defer {
                        picker.removeAll()
                        busy = false
                    }
                    for item in selected {
                        if let bytes = try? await item.loadTransferable(type: Data.self),
                            let image = UIImage(data: bytes)
                        {
                            add(image)
                        } else {
                            store.failure(L("Couldn't read a photo. Choose one saved on this iPhone."))
                        }
                    }
                }
            }
    }
    func add(_ image: UIImage) {
        do { photos.append(try store.add(image)) } catch { store.failure(error.localizedDescription) }
    }
}

struct Styles: View {
    @EnvironmentObject var store: Store
    @Binding var finish: Finish
    var body: some View {
        Text(L("Vault style")).sectionHeading()
        ScrollViewReader { reader in
            Strip {
                ForEach(Finish.allCases) { f in
                    Button {
                        if store.data.earned(f) {
                            finish = f
                            store.tick()
                        } else {
                            store.issue = f.reward
                        }
                    } label: {
                        HStack {
                            Image(f.frameAsset).resizable().scaledToFit().frame(width: 29, height: 29)
                            Text(f.title)
                            if !store.data.earned(f) { Image(systemName: "lock.fill") }
                        }.pill(f == finish)
                    }.buttonStyle(.plain)
                }
            }
            .onAppear { reader.scrollTo(finish, anchor: .center) }
        }
    }
}

struct Editor: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var v: Vault
    private enum Step: Hashable { case message, date, style }
    @State private var path: [Step] = []
    @State var saving = false
    @State var busy = false
    @State var cancelling = false
    @State var spin = 0
    @State var askReminder = false
    @State var saved = false
    var whenChoices: [String] {
        [L("I need a smile"), L("I feel lonely"), L("I reach my goal"), L("I miss home"), L("I can't sleep")]
    }
    var body: some View {
        NavigationStack(path: $path) {
            screen(.message)
                .navigationDestination(for: Step.self) { screen($0) }
        }.disabled((saving && !askReminder) || busy)
            .interactiveDismissDisabled()
            .confirmationDialog(L("Keep this vault?"), isPresented: $cancelling, titleVisibility: .visible) {
                Button(L("Save draft")) { if store.put(v) { store.editor = nil } }
                Button(L("Discard changes"), role: .destructive) { store.editor = nil }
                Button(L("Cancel"), role: .cancel) {}
            }
            .onChange(of: phase) {
                if phase == .background && !saved && (v.hasContent || !v.name.isEmpty) { store.put(v) }
            }
            .alert(L("Get a reminder?"), isPresented: $askReminder) {
                Button(L("Enable")) {
                    close()
                    Task { await store.notificationAccess() }
                }
                Button(L("Not now"), role: .cancel) { close() }
            } message: {
                Text(L("A silent notification will let you know when your vault is ready."))
            }
    }
    private func screen(_ step: Step) -> some View {
        let total = v.kind.timed ? 3 : 2
        let number = step == .message ? 1 : step == .date ? 2 : total
        let valid = step == .message ? messageValid : step == .style || v.unlock > Date()
        return Feed {
            switch step {
            case .message: contents
            case .date: schedule
            case .style: design
            }
        }
        .floatingAction {
            Button {
                if step == .style {
                    seal()
                } else {
                    path.append(step == .message && v.kind.timed ? .date : .style)
                    store.tick()
                }
            } label: {
                Label(step == .style ? L("Seal vault") : L("Continue"),
                      systemImage: step == .style ? "bolt.fill" : "arrow.right")
            }.disabled(!valid).opacity(valid ? 1 : 0.46)
        }
        .page(v.kind.title)
        .keyboardDismissButton()
        .toolbar {
            if step == .message {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if v.hasContent || !v.name.isEmpty || !v.prompt.isEmpty || store.get(v.id) != nil {
                            cancelling = true
                        } else {
                            store.editor = nil
                        }
                    } label: {
                        Image(systemName: "xmark")
                    }
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Text("\(number)/\(total)").font(.headline).foregroundStyle(Color.gold)
            }
        }
    }
    var messageValid: Bool {
        v.hasContent && (v.kind != .when || !v.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
    @ViewBuilder var contents: some View {
        Gem(v.kind.gem, 65)
        TextField(L("Vault name (optional)"), text: $v.name).plate()
        if v.kind == .when || v.kind == .letter || v.kind == .prediction || !v.prompt.isEmpty {
            if v.kind == .when { Text(L("Open when…")).sectionHeading() }
            TextField(
                v.kind == .when ? L("Choose or type a moment") : L("Question (optional)"), text: $v.prompt,
                axis: .vertical
            ).plate()
            if v.kind == .when {
                Strip {
                    ForEach(whenChoices, id: \.self) { s in
                        Button {
                            v.prompt = s
                        } label: {
                            Text(s).pill(s == v.prompt)
                        }
                    }
                }
            } else if v.kind == .letter || v.kind == .prediction {
                Button {
                    v.prompt = Questions.prompts.filter { $0 != v.prompt }.randomElement() ?? ""
                } label: {
                    Label(L("Give me an idea"), systemImage: "sparkles")
                }
            }
        }
        if v.kind == .surprise {
            Picker("", selection: $v.pass) {
                Text(L("For me")).tag(false)
                Text(L("For a friend")).tag(true)
            }.pickerStyle(.segmented)
            if v.pass { TextField(L("For…"), text: $v.recipient).plate() }
        }
        TextField(
            v.kind == .surprise && !v.pass ? L("One surprise per line…") : L("Write a message…"), text: $v.note,
            axis: .vertical
        )
        .lineLimit(4...12).plate()
        PhotoInput(photos: $v.photos, busy: $busy)
        HStack {
            Text(L("Mood")).font(.subheadline.bold())
            Spacer()
            ForEach(["🥰", "🥳", "🥹", "😌", "🤩"], id: \.self) { m in
                Button {
                    v.mood = v.mood == m ? "" : m
                } label: {
                    Text(m).font(.title2).padding(5).background(
                        v.mood == m ? Color.orchid.opacity(0.55) : .clear, in: Circle())
                }
            }
        }
        if !v.hasContent {
            Text(L("Add a note or photo to continue.")).font(.footnote).foregroundStyle(Color.soft)
        } else if v.kind == .when && !messageValid {
            Text(L("Choose a moment above.")).font(.footnote).foregroundStyle(Color.gold)
        }
    }
    @ViewBuilder var schedule: some View {
        Gem(12, 66)
        Text(L("When should it open?")).font(.title2.bold())
        Strip {
            ForEach([1, 7, 30, 90, 180, 365], id: \.self) { n in
                Button {
                    v.unlock = Date().plus(n)
                } label: {
                    Text(n == 1 ? L("Tomorrow") : "\(n) " + L("days")).pill(
                        Calendar.current.isDate(v.unlock, inSameDayAs: Date().plus(n)))
                }
            }
        }
        DatePicker("", selection: $v.unlock, in: Date()...).labelsHidden().datePickerStyle(.wheel)
            .frame(maxWidth: .infinity).background(
                Color.panel.opacity(0.6), in: RoundedRectangle(cornerRadius: 21))
        DatePicker(L("Calendar"), selection: $v.unlock, in: Date()...).datePickerStyle(.compact)
        Text(L("You can open early after confirming.")).font(.subheadline).foregroundStyle(Color.soft)
    }
    @ViewBuilder var design: some View {
        Text(L("Set your combination")).font(.title2.bold())
        Cabinet(
            finish: v.finish, pack: v.pack, code: $v.code, touch: true, correct: saving ? v.code : nil, spin: spin,
            glow: true
        )
        .frame(maxWidth: 278).neonDecor(v).scaleEffect(saving ? 0.84 : 1)
        Button {
            v.code = (0..<3).map { _ in v.pack.icons.randomElement() ?? 0 }
            v.hints = ["", "", ""]
            spin += 1
            store.tick()
        } label: {
            Label(L("Random code"), systemImage: "arrow.triangle.2.circlepath").pill()
        }
        Text(L("Swipe each reel. The middle row is your code. Remember the last symbol.")).font(.footnote)
            .foregroundStyle(Color.soft)
        Styles(finish: $v.finish)
        Text(L("Symbols")).sectionHeading()
        Strip {
            ForEach(store.data.packs) { pack in
                Button {
                    v.pack = pack
                    v.code = Array(pack.icons.prefix(3))
                    v.hints = ["", "", ""]
                } label: {
                    HStack {
                        Gem(pack.icons[0], 23)
                        Text(pack.title)
                    }.pill(v.pack == pack)
                }
            }
        }
        NeonOptions(v: $v)
        DisclosureGroup(L("Add personal clues")) {
            ForEach(0..<3, id: \.self) { i in
                HStack {
                    Gem(v.code[i], 34)
                    TextField(L("What does it mean to you?"), text: $v.hints[i])
                }.plate()
            }
        }
    }
    func seal() {
        guard !saving else { return }
        let opening = Calendar.current.dateInterval(of: .minute, for: v.unlock)?.start ?? v.unlock
        guard !v.kind.timed || opening > Date() else {
            path = [.date]
            store.issue = L("Select a future time.")
            return
        }
        var copy = v
        copy.unlock = opening
        copy.draft = false
        copy.created = Date()
        copy.name = v.name.trimmingCharacters(in: .whitespacesAndNewlines)
        if copy.name.isEmpty {
            copy.name = copy.kind == .when ? copy.kind.title + " " + copy.prompt : copy.kind.title
        }
        guard store.put(copy) else { return }
        saved = true
        store.tick(true)
        spin += 1
        withAnimation(reduced ? nil : .easeInOut(duration: 0.8)) { saving = true }
        Task {
            try? await Task.sleep(for: .seconds(reduced ? 0.12 : 0.98))
            if copy.kind.timed && !store.data.reminders && !UserDefaults.standard.bool(forKey: "asked") {
                UserDefaults.standard.set(true, forKey: "asked")
                askReminder = true
            } else {
                close()
            }
        }
    }
    func close() {
        store.selected = v.id
        store.tab = 0
        store.path = []
        store.editor = nil
    }
}
