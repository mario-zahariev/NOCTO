import SwiftUI
import NOCTOCore
import PhotosUI
import UIKit
import ImageIO

struct NightProfile: View {
    let venues: [Venue]
    let snapshot: OperationalSnapshot
    @EnvironmentObject private var favorites: FavoritesManager
    @Environment(\.dynamicTypeSize) private var typeSize
    @AppStorage("night.name") private var displayName = ""
    @AppStorage("night.rhythm") private var rhythm = "Без предпочитание"
    @AppStorage("night.opaque") private var opaque = false
    @AppStorage("night.haptics") private var haptics = true
    @State private var avatar: UIImage?
    @State private var editing = false
    @State private var confirmRemoval = false

    var body: some View {
        NightPage {
            Text("Профил").font(.title.bold())
            VStack(alignment: .leading, spacing: 16) {
                Text("NOCTO  NIGHT PASS").font(.caption.bold()).tracking(1.6).foregroundStyle(NoctoTheme.accent)
                let identity = typeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                    : AnyLayout(HStackLayout(spacing: 14))
                identity {
                    NightPortrait(image: avatar)
                        .frame(width: 76, height: 76)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(displayName.isEmpty ? "Твоят профил" : displayName).font(.title3.bold())
                        Text("София").font(.subheadline).foregroundStyle(NoctoTheme.textSecondary)
                        Button("Редактирай") { editing = true }.font(.footnote.bold()).frame(minHeight: 44)
                    }
                }
                Divider()
                profileValue("Нощен ритъм", value: rhythm)
                profileValue("Запазени места", value: "\(favorites.favoriteVenues(in: venues).count)")
            }
            .font(.subheadline)
            .nightPanel(glass: true)
            Text("Настройки").font(.headline)
            VStack(spacing: 14) {
                Toggle("Намалена прозрачност", isOn: $opaque)
                Divider()
                Toggle("Тактилна обратна връзка", isOn: $haptics)
            }
            .font(.subheadline.weight(.medium)).nightPanel()
            privacy
            #if DEBUG
            NavigationLink("Админ · само за разработка") {
                AdminDashboardView(venues: venues, favorites: favorites, snapshot: snapshot)
                    .toolbar(.visible, for: .navigationBar)
            }
            .frame(minHeight: 44)
            #endif
        }
        .onAppear { avatar = PortraitStore.load() }
        .sheet(isPresented: $editing) {
            PassEditor(name: displayName, rhythm: rhythm, initial: avatar) { name, choice, image in
                displayName = name
                rhythm = choice
                avatar = image
            }
        }
    }

    @ViewBuilder
    private func profileValue(_ label: String, value: String) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                Text(value).foregroundStyle(NoctoTheme.textSecondary)
            }
            .accessibilityElement(children: .combine)
        } else {
            LabeledContent(label, value: value)
        }
    }

    private var privacy: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink("Поверителност") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Локация").font(.headline)
                        Text("„Наблизо“ използва еднократна позиция само по твой избор. Можеш да откажеш достъп.")
                        Text("Позицията се изчиства на заден план или най-късно пет минути след измерването.")
                        Text("Профил и любими").font(.headline)
                        Text("Профилът и запазените идентификатори остават локално и може да попаднат в архив на устройството.")
                        Text("Снимката се пази като изрязано копие. Можеш да я премахнеш от „Редактирай“.")
                        Text("Карти и външни сайтове").font(.headline)
                        Text("Картата използва услуги на Apple. При търсене Карти получава името и адреса на мястото.")
                        Text("Външните сайтове имат свои правила. NOCTO няма акаунти и не изпраща любимите ти към свой сървър.")
                        if let url = URL(string: "https://www.apple.com/privacy/") {
                            Link("Поверителност на Apple", destination: url)
                        }
                    }
                    .padding()
                }
                .navigationTitle("Поверителност")
                .toolbar(.visible, for: .navigationBar)
            }
            .frame(minHeight: 44)
            if !favorites.favoriteIDs.isEmpty {
                Button("Изтрий всички любими", role: .destructive) { confirmRemoval = true }
                    .frame(minHeight: 44)
                    .confirmationDialog("Да изтрия ли и запазените места извън каталога?", isPresented: $confirmRemoval,
                                        titleVisibility: .visible) {
                        Button("Изтрий всички любими", role: .destructive) { favorites.removeAll() }
                        Button("Отказ", role: .cancel) {}
                    }
            }
        }
        .nightPanel()
    }
}

private enum PortraitStore {
    static var file: URL { URL.applicationSupportDirectory.appending(path: "night-portrait.jpg") }

    static func load() -> UIImage? {
        guard let data = try? Data(contentsOf: file) else { return nil }
        return UIImage(data: data)
    }

    static func save(_ image: UIImage?) throws {
        let manager = FileManager.default
        if let image {
            try manager.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard let data = image.jpegData(compressionQuality: 0.88) else { throw CocoaError(.fileWriteUnknown) }
            try data.write(to: file, options: [.atomic, .completeFileProtection])
        } else if manager.fileExists(atPath: file.path) {
            try manager.removeItem(at: file)
        }
    }

    nonisolated static func thumbnail(_ data: Data) async -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 1600
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

private struct PassEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var rhythm: String
    let initial: UIImage?
    let commit: (String, String, UIImage?) -> Void
    @State private var selection: PhotosPickerItem?
    @State private var draft: UIImage?
    @State private var changed = false
    @State private var loading = false
    @State private var error: String?
    @State private var zoom = 1.0
    @State private var offset = CGSize.zero
    @GestureState private var translation = CGSize.zero
    private let side: CGFloat = 216
    private var source: UIImage? { changed ? draft : initial }

    init(name: String, rhythm: String, initial: UIImage?, commit: @escaping (String, String, UIImage?) -> Void) {
        _name = State(initialValue: name)
        _rhythm = State(initialValue: rhythm)
        self.initial = initial
        self.commit = commit
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    crop
                    if source != nil {
                        Slider(value: $zoom, in: 1...3).accessibilityLabel("Мащаб")
                    }
                    PhotosPicker(selection: $selection, matching: .images) {
                        Label("Избери снимка", systemImage: "photo")
                    }
                    .frame(minHeight: 44)
                    if source != nil {
                        Button("Върни силуета", role: .destructive) {
                            selection = nil
                            draft = nil
                            changed = true
                            error = nil
                        }
                        .frame(minHeight: 44)
                    }
                    if loading { ProgressView() }
                    if let error { Text(error).font(.footnote).foregroundStyle(.orange) }
                    TextField("Твоето име", text: $name).textFieldStyle(.roundedBorder)
                    Picker("Нощен ритъм", selection: $rhythm) {
                        ForEach(["Без предпочитание", "Коктейл и разговор", "След 02:00", "До сутринта"], id: \.self) {
                            Text($0).tag($0)
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("Night Pass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Отказ") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Запази", action: save).disabled(loading) }
            }
            .task(id: selection) { await readPhoto() }
        }
    }

    private var crop: some View {
        ZStack {
            if let source {
                let rect = rectangle(source, drag: translation)
                Image(uiImage: source).resizable().frame(width: rect.width, height: rect.height)
                    .offset(x: rect.midX - side / 2, y: rect.midY - side / 2)
            } else {
                NightPortrait(image: nil)
            }
        }
        .frame(width: side, height: side)
        .clipShape(Circle()).contentShape(Circle())
        .gesture(DragGesture().updating($translation) { value, state, _ in
            state = value.translation
        }.onEnded { value in
            guard let source else { return }
            let rect = rectangle(source, drag: value.translation)
            offset = CGSize(width: rect.midX - side / 2, height: rect.midY - side / 2)
        })
    }

    private func rectangle(_ image: UIImage, drag: CGSize) -> CGRect {
        let scale = side * CGFloat(zoom) / min(image.size.width, image.size.height)
        let width = image.size.width * scale
        let height = image.size.height * scale
        let left = (side - width) / 2 + offset.width + drag.width
        let top = (side - height) / 2 + offset.height + drag.height
        return CGRect(x: min(0, max(side - width, left)), y: min(0, max(side - height, top)), width: width, height: height)
    }

    private func readPhoto() async {
        guard let selection else {
            loading = false
            return
        }
        loading = true
        defer { if !Task.isCancelled { loading = false } }
        guard let data = try? await selection.loadTransferable(type: Data.self),
              let image = await PortraitStore.thumbnail(data) else {
            if !Task.isCancelled { error = "Неуспешно зареждане на снимката." }
            return
        }
        guard !Task.isCancelled else { return }
        draft = UIImage(cgImage: image)
        zoom = 1
        offset = .zero
        changed = true
        error = nil
    }

    private func save() {
        let image = source.map { input in
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            format.opaque = true
            return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { _ in
                input.draw(in: rectangle(input, drag: .zero))
            }
        }
        do {
            if changed || zoom != 1 || offset != .zero { try PortraitStore.save(image) }
            commit(String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40)), rhythm, image)
            dismiss()
        } catch {
            self.error = "Снимката не беше запазена. Провери свободното място и опитай отново."
        }
    }
}

private struct NightPortrait: View {
    let image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(colors: [Color(hex: "#303448"), .black], startPoint: .top, endPoint: .bottom)
                GeometryReader { proxy in
                    let size = proxy.size.width
                    let shade = LinearGradient(colors: [.gray, .black, Color(hex: "#23192E")],
                                               startPoint: .topLeading, endPoint: .bottomTrailing)
                    Ellipse().fill(shade).frame(width: size * 0.86, height: size * 0.52)
                        .position(x: size * 0.5, y: size * 0.98)
                    Capsule().fill(shade).frame(width: size * 0.52, height: size * 0.64)
                        .position(x: size * 0.5, y: size * 0.44)
                    Capsule().fill(LinearGradient(colors: [.orange, NoctoTheme.accent, NoctoTheme.ultraviolet],
                                                  startPoint: .bottomLeading, endPoint: .topTrailing))
                        .frame(width: size * 0.55, height: size * 0.145)
                        .shadow(color: NoctoTheme.ultraviolet.opacity(0.7), radius: 5)
                        .position(x: size * 0.5, y: size * 0.43)
                }
            }
        }
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(.white.opacity(0.24)))
        .accessibilityLabel(image == nil ? "Силует по подразбиране" : "Профилна снимка")
    }
}
