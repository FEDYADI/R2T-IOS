// R2T ana ekranı. Android-dəki showPublicChat() və addNavigation() funksiyalarının iOS qarşılığı.
import SwiftUI
import UIKit
import PhotosUI

private func c(_ r: Int, _ g: Int, _ b: Int) -> Color {
    Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
}
private let bgColor = c(8, 11, 23)
private let surface = c(17, 23, 42)
private let lineColor = c(36, 47, 78)
private let muted = c(163, 178, 210)
private let accent = c(47, 123, 255)
private let accent2 = c(34, 211, 255)
private let glassStroke = c(76, 141, 255).opacity(0.2)

private func int(_ value: Any?) -> Int {
    if let n = value as? NSNumber { return n.intValue }
    if let s = value as? String { return Int(s) ?? 0 }
    return 0
}

private func mediaURL(_ path: String) -> URL? {
    if path.isEmpty { return nil }
    if path.hasPrefix("http") { return URL(string: path) }
    return URL(string: R2TAPI.baseURL.absoluteString + (path.hasPrefix("/") ? path : "/" + path))
}

private func shortCount(_ value: Int) -> String {
    let n = Double(value)
    if value < 1000 { return "\(value)" }
    let f = NumberFormatter()
    f.maximumFractionDigits = 1
    f.minimumIntegerDigits = 1
    if value < 1_000_000 { return (f.string(from: NSNumber(value: n / 1000)) ?? "") + "K" }
    return (f.string(from: NSNumber(value: n / 1_000_000)) ?? "") + "M"
}

@MainActor
private func t(_ key: String) -> String {
    let table: [String: [String]] = [
        "posts": ["Postlar", "Posts", "Публикации", "Gönderiler"],
        "following": ["İzlədiklərim", "Following", "Подписки", "Takip ettiklerim"],
        "today": ["Bu gün nələr var?", "What's happening today?", "Что нового сегодня?", "Bugün neler var?"],
        "share": ["Paylaş", "Share", "Поделиться", "Paylaş"],
        "search": ["İstifadəçi və ya paylaşım axtar...", "Search users or posts...", "Поиск пользователей или публикаций...", "Kullanıcı veya gönderi ara..."],
        "empty": ["Hələ paylaşım yoxdur", "No posts yet", "Пока нет публикаций", "Henüz gönderi yok"],
        "copy": ["Linki kopyala", "Copy link", "Копировать ссылку", "Bağlantıyı kopyala"],
        "copied": ["Link kopyalandı", "Link copied", "Ссылка скопирована", "Bağlantı kopyalandı"],
        "delete": ["Postu sil", "Delete post", "Удалить пост", "Gönderiyi sil"],
        "deleteTitle": ["Paylaşım silinsin?", "Delete post?", "Удалить публикацию?", "Gönderi silinsin mi?"],
        "cancel": ["Ləğv et", "Cancel", "Отмена", "İptal"],
        "remove": ["Sil", "Delete", "Удалить", "Sil"],
        "max": ["Maksimum 2000 simvol", "Maximum 2000 characters", "Максимум 2000 символов", "En fazla 2000 karakter"],
        "error": ["Bağlantı xətası", "Connection error", "Ошибка соединения", "Bağlantı hatası"],
    ]
    let index: Int
    switch R2TLocalization.shared.language {
    case .az: index = 0
    case .en: index = 1
    case .ru: index = 2
    case .tr: index = 3
    }
    return table[key]?[index] ?? key
}

// MARK: - Server

private struct FeedError: LocalizedError {
    let errorDescription: String?
}

private func api(_ method: String, _ path: String, body: Data? = nil,
                 type: String = "application/json") async throws -> [String: Any] {
    guard let url = URL(string: R2TAPI.baseURL.absoluteString + path) else {
        throw FeedError(errorDescription: "URL")
    }
    var request = URLRequest(url: url)
    request.httpMethod = method
    request.timeoutInterval = 60
    request.setValue("Bearer " + (R2TAPI.loadToken() ?? ""), forHTTPHeaderField: "Authorization")
    if let body = body {
        request.httpBody = body
        request.setValue(type, forHTTPHeaderField: "Content-Type")
    }
    let (data, response) = try await URLSession.shared.data(for: request)
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode), let result = json else {
        throw FeedError(errorDescription: json?["error"] as? String ?? "HTTP xətası")
    }
    return result
}

// MARK: - Model

struct FeedPost: Identifiable {
    let raw: [String: Any]
    let id: Int
    let userId: Int
    let username: String
    let name: String
    let avatar: String
    let content: String
    let verified: Bool
    let images: [String]
    var likes: Int
    var comments: Int
    var reposts: Int
    var liked: Bool
    var reposted: Bool

    init(_ o: [String: Any]) {
        raw = o
        id = int(o["id"])
        userId = int(o["user_id"])
        username = o["username"] as? String ?? "user"
        let full = (o["name"] as? String ?? "").trimmingCharacters(in: .whitespaces)
        name = full.isEmpty ? username : full
        avatar = o["avatar"] as? String ?? ""
        content = o["content"] as? String ?? ""
        verified = int(o["verified"]) == 1
        var list = (o["images"] as? [String] ?? []).filter { !$0.isEmpty }
        if list.isEmpty, let one = o["image"] as? String, !one.isEmpty { list = [one] }
        images = Array(list.prefix(6))
        likes = int(o["likes"])
        comments = int(o["comments"])
        reposts = int(o["reposts"])
        liked = int(o["liked"]) == 1
        reposted = int(o["reposted"]) == 1
    }
}

struct FeedUser: Identifiable {
    let id: Int
    let name: String
    let username: String
    let avatar: String

    init(_ o: [String: Any]) {
        id = int(o["id"])
        username = o["username"] as? String ?? ""
        name = o["name"] as? String ?? username
        avatar = o["avatar"] as? String ?? ""
    }
}

@MainActor
final class FeedModel: ObservableObject {
    @Published var posts: [FeedPost] = []
    @Published var users: [FeedUser] = []
    @Published var loading = false
    @Published var publishing = false
    @Published var message = ""
    var tab = 0
    var query = ""
    var ownId = 0
    private var generation = 0

    func load() async {
        generation += 1
        let current = generation
        loading = true
        do {
            var path = "/api/posts"
            if !query.isEmpty {
                let q = query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                path += "?q=" + q
            }
            var list = (try await api("GET", path)["posts"] as? [[String: Any]] ?? []).map(FeedPost.init)
            if tab == 1 {
                let following = try await api("GET", "/api/following-list/\(ownId)")
                let ids = Set((following["users"] as? [[String: Any]] ?? []).map { int($0["id"]) })
                list = list.filter { ids.contains($0.userId) }
            }
            guard current == generation else { return }
            posts = list
            message = ""
        } catch {
            guard current == generation else { return }
            if !(error is CancellationError) { message = error.localizedDescription }
        }
        loading = false
    }

    func searchUsers() async {
        guard !query.isEmpty else {
            users = []
            return
        }
        let q = query.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
        let list = (try? await api("GET", "/api/users?q=" + q))?["users"] as? [[String: Any]] ?? []
        users = list.map(FeedUser.init).filter { $0.id > 0 }
    }

    private func change(_ id: Int, _ body: (inout FeedPost) -> Void) {
        if let i = posts.firstIndex(where: { $0.id == id }) { body(&posts[i]) }
    }

    func like(_ id: Int) async {
        do {
            let r = try await api("POST", "/api/posts/\(id)/like", body: Data("{}".utf8))
            change(id) {
                $0.liked = int(r["liked"]) == 1
                if r["likes"] != nil { $0.likes = int(r["likes"]) }
            }
        } catch { message = error.localizedDescription }
    }

    func repost(_ id: Int) async {
        do {
            let r = try await api("POST", "/api/posts/\(id)/repost", body: Data("{}".utf8))
            change(id) {
                $0.reposted = int(r["reposted"]) == 1
                if r["reposts"] != nil { $0.reposts = int(r["reposts"]) }
            }
        } catch { message = error.localizedDescription }
    }

    func delete(_ id: Int) async {
        do {
            _ = try await api("DELETE", "/api/posts/\(id)")
            posts.removeAll { $0.id == id }
        } catch { message = error.localizedDescription }
    }

    func publish(_ text: String, images: [Data]) async -> Bool {
        guard text.count <= 2000 else {
            message = t("max")
            return false
        }
        publishing = true
        defer { publishing = false }
        do {
            if images.isEmpty {
                let body = try JSONSerialization.data(withJSONObject: ["content": text])
                _ = try await api("POST", "/api/posts", body: body)
            } else {
                let boundary = "R2T-" + UUID().uuidString
                var body = Data()
                body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"content\"\r\n\r\n\(text)\r\n".utf8))
                for (i, image) in images.enumerated() {
                    body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"images\"; filename=\"photo\(i).jpg\"\r\nContent-Type: image/jpeg\r\n\r\n".utf8))
                    body.append(image)
                    body.append(Data("\r\n".utf8))
                }
                body.append(Data("--\(boundary)--\r\n".utf8))
                _ = try await api("POST", "/api/posts/images", body: body,
                                  type: "multipart/form-data; boundary=\(boundary)")
            }
            await load()
            return true
        } catch {
            message = error.localizedDescription
            return false
        }
    }
}

// MARK: - Effektlər

private struct Aurora: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let phase = timeline.date.timeIntervalSinceReferenceDate
                    .truncatingRemainder(dividingBy: 14) / 14
                let co = CGFloat(cos(phase * 2 * Double.pi))
                let si = CGFloat(sin(phase * 2 * Double.pi))
                let ctx = context
                let w = size.width, h = size.height
                ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(c(4, 8, 18)))
                func glow(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color, _ alpha: Double) {
                    let rect = CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)
                    ctx.fill(Path(ellipseIn: rect), with: .radialGradient(
                        Gradient(colors: [color.opacity(alpha), color.opacity(0)]),
                        center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
                }
                glow(w * (0.25 + 0.25 * co), h * (0.18 + 0.08 * si), w * 0.85, c(47, 107, 255), 0.33)
                glow(w * (0.75 - 0.25 * co), h * (0.55 + 0.15 * si), w * 0.80, c(177, 76, 255), 0.25)
                glow(w * (0.50 + 0.35 * si), h * 0.90, w * 0.70, c(0, 217, 255), 0.20)
            }
        }
        .ignoresSafeArea()
    }
}

private struct ShimmerBrand: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let p = timeline.date.timeIntervalSinceReferenceDate
                .truncatingRemainder(dividingBy: 2.6) / 2.6
            Text("R2T")
                .font(.system(size: 26, weight: .bold))
                .kerning(1)
                .foregroundStyle(LinearGradient(
                    colors: [accent, accent2, .white, accent2, accent, accent2, .white, accent2, accent],
                    startPoint: UnitPoint(x: p - 1, y: 0.5),
                    endPoint: UnitPoint(x: p + 1, y: 0.5)))
        }
    }
}

private struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

private struct Appear: ViewModifier {
    let index: Int
    @State private var shown = false

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 46)
            .scaleEffect(shown ? 1 : 0.94)
            .onAppear {
                withAnimation(.spring(response: 0.45, dampingFraction: 0.75)
                    .delay(Double(min(index, 6)) * 0.09)) { shown = true }
            }
    }
}

private struct Avatar: View {
    let path: String
    let size: CGFloat

    var body: some View {
        ZStack {
            Image("ReelDefaultAvatar").resizable().scaledToFill()
            if let url = mediaURL(path) {
                RemoteProfileImage(url: url).id(url)
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .contentShape(Circle())
    }
}

private struct Icon: View {
    let name: String
    var size: CGFloat = 24

    var body: some View {
        Image(name).resizable().scaledToFit().frame(width: size, height: size)
    }
}

private struct ShareGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let cx = rect.midX, cy = rect.midY
        let h = min(rect.width, rect.height) * 0.8 * 0.30 * 1.25
        var p = Path()
        p.move(to: CGPoint(x: cx - h * 0.82, y: cy - h * 0.02))
        p.addLine(to: CGPoint(x: cx - h * 0.82, y: cy + h * 0.48))
        p.addQuadCurve(to: CGPoint(x: cx - h * 0.62, y: cy + h * 0.65),
                       control: CGPoint(x: cx - h * 0.82, y: cy + h * 0.65))
        p.addLine(to: CGPoint(x: cx + h * 0.62, y: cy + h * 0.65))
        p.addQuadCurve(to: CGPoint(x: cx + h * 0.82, y: cy + h * 0.48),
                       control: CGPoint(x: cx + h * 0.82, y: cy + h * 0.65))
        p.addLine(to: CGPoint(x: cx + h * 0.82, y: cy - h * 0.02))
        p.move(to: CGPoint(x: cx, y: cy + h * 0.22))
        p.addLine(to: CGPoint(x: cx, y: cy - h * 0.72))
        p.move(to: CGPoint(x: cx - h * 0.34, y: cy - h * 0.38))
        p.addLine(to: CGPoint(x: cx, y: cy - h * 0.72))
        p.addLine(to: CGPoint(x: cx + h * 0.34, y: cy - h * 0.38))
        return p
    }
}

// MARK: - Aşağı menyu

// Android sırası: ana, mesaj, qrup, axtarış, profil, reels
private let navTabs = [0, 1, 2, 4, 3]
private let navOutline = ["sn_home", "sn_chat", "sn_groups", "sn_search"]
private let navFilled = ["sn_home_fill", "sn_chat_fill", "sn_groups_fill", "sn_search_bold"]

struct R2TNavBar: View {
    @Binding var selected: Int
    let avatar: String
    let onReels: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Rectangle().fill(lineColor).frame(height: 1)
            GeometryReader { geo in
                let slot = (geo.size.width - 8) / 6
                let index = CGFloat(navTabs.firstIndex(of: selected) ?? 0)
                ZStack(alignment: .bottomLeading) {
                    HStack(spacing: 0) {
                        ForEach(0..<6, id: \.self) { i in
                            Button { tap(i) } label: {
                                item(i).frame(width: slot, height: 46).contentShape(Rectangle())
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                    .padding(.horizontal, 4)
                    .padding(.bottom, 8)
                    Circle().fill(accent2).frame(width: 5, height: 5)
                        .offset(x: 4 + index * slot + (slot - 5) / 2, y: -5)
                        .animation(.spring(response: 0.34, dampingFraction: 0.65), value: selected)
                }
            }
            .frame(height: 56)
        }
        .background(bgColor.ignoresSafeArea(edges: .bottom))
    }

    private func tap(_ i: Int) {
        if i == 5 { onReels() } else { selected = navTabs[i] }
    }

    @ViewBuilder
    private func item(_ i: Int) -> some View {
        if i == 5 {
            Icon(name: "r2t_reels", size: 27).foregroundColor(muted)
        } else {
            let active = navTabs[i] == selected
            Group {
                if i == 4 {
                    Avatar(path: avatar, size: 26)
                        .opacity(active ? 1 : 0.75)
                        .frame(width: 34, height: 34)
                        .overlay(Circle().stroke(active ? accent2 : lineColor, lineWidth: 2))
                } else {
                    Icon(name: active ? navFilled[i] : navOutline[i], size: 27)
                        .foregroundColor(active ? .white : muted)
                }
            }
            .scaleEffect(active ? 1 : 0.92)
            .animation(.spring(response: 0.38, dampingFraction: 0.5), value: active)
        }
    }
}

// MARK: - Kamera

private struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: CameraPicker
        init(_ parent: CameraPicker) { self.parent = parent }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage { parent.onImage(image) }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

private struct Attachment: Identifiable {
    let id = UUID()
    let image: UIImage
}

private func jpeg(_ image: UIImage) -> Data? {
    let longest = max(image.size.width, image.size.height)
    let scale = longest > 1920 ? 1920 / longest : 1
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    let resized = UIGraphicsImageRenderer(size: size, format: format).image { _ in
        image.draw(in: CGRect(origin: .zero, size: size))
    }
    return resized.jpegData(compressionQuality: 0.85)
}

// MARK: - Ana ekran

struct HomeFeedView: View {
    let ownId: Int
    let refresh: Int
    let startWithSearch: Bool
    let openMenu: () -> Void
    let openMessages: () -> Void
    let openProfile: (Int) -> Void
    let openComments: ([String: Any]) -> Void

    init(ownId: Int, refresh: Int, startWithSearch: Bool,
         openMenu: @escaping () -> Void, openMessages: @escaping () -> Void,
         openProfile: @escaping (Int) -> Void, openComments: @escaping ([String: Any]) -> Void) {
        self.ownId = ownId
        self.refresh = refresh
        self.startWithSearch = startWithSearch
        self.openMenu = openMenu
        self.openMessages = openMessages
        self.openProfile = openProfile
        self.openComments = openComments
    }

    @StateObject private var model = FeedModel()
    @ObservedObject private var localization = R2TLocalization.shared
    @State private var tab = 0
    @State private var searching = false
    @State private var query = ""
    @State private var draft = ""
    @State private var attachments: [Attachment] = []
    @State private var picks: [PhotosPickerItem] = []
    @State private var showCamera = false
    @State private var composerHidden = false
    @State private var deleteID = 0
    @State private var askDelete = false
    @State private var breathe = false

    var body: some View {
        ZStack {
            Aurora()
            VStack(spacing: 8) {
                header
                if searching { searchPanel }
                tabBar
                if !searching {
                    if !composerHidden {
                        composer.transition(.move(edge: .top).combined(with: .opacity))
                    }
                    composerToggle
                }
                if !model.message.isEmpty {
                    Text(model.message).font(.system(size: 12)).foregroundColor(.orange)
                }
                feed
            }
            .padding(.horizontal, 12)
        }
        .foregroundColor(.white)
        .task {
            model.ownId = ownId
            if startWithSearch { searching = true }
            await model.load()
        }
        .task(id: query) {
            guard query != model.query else { return }
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            model.query = query.trimmingCharacters(in: .whitespaces)
            await model.searchUsers()
            await model.load()
        }
        .onChange(of: refresh) { _ in Task { await model.load() } }
        .onChange(of: picks) { items in
            guard !items.isEmpty else { return }
            Task {
                for item in items where attachments.count < 6 {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        attachments.append(Attachment(image: image))
                    }
                }
                picks = []
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraPicker { image in
                if attachments.count < 6 { attachments.append(Attachment(image: image)) }
            }
            .ignoresSafeArea()
        }
        .alert(t("deleteTitle"), isPresented: $askDelete) {
            Button(t("cancel"), role: .cancel) {}
            Button(t("remove"), role: .destructive) {
                let id = deleteID
                Task { await model.delete(id) }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Button(action: openMenu) {
                HStack(spacing: 10) {
                    Image("R2TLogo").resizable().scaledToFit()
                        .frame(width: 40, height: 40)
                        .scaleEffect(breathe ? 1.12 : 1)
                        .onAppear {
                            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
                                breathe = true
                            }
                        }
                    ShimmerBrand()
                }
            }
            .buttonStyle(.plain)
            Spacer()
            headerButton("sn_search") {
                withAnimation(.easeOut(duration: 0.25)) { searching.toggle() }
                if !searching { query = "" }
            }
            headerButton("sn_send", openMessages)
        }
        .padding(.top, 4)
    }

    private func headerButton(_ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Icon(name: icon, size: 24).padding(9).contentShape(Circle())
        }
        .buttonStyle(PressStyle())
    }

    private var tabBar: some View {
        HStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { i in
                Button {
                    guard tab != i else { return }
                    tab = i
                    model.tab = i
                    model.posts = []
                    Task { await model.load() }
                } label: {
                    VStack(spacing: 7) {
                        Text(t(i == 0 ? "posts" : "following"))
                            .font(.system(size: 15, weight: tab == i ? .bold : .regular))
                        Capsule().fill(tab == i ? accent2 : .clear).frame(width: 64, height: 3)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var searchPanel: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                TextField(t("search"), text: $query)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .padding(.horizontal, 14)
                    .frame(height: 48)
                    .background(surface, in: RoundedRectangle(cornerRadius: 18))
                    .overlay(RoundedRectangle(cornerRadius: 18).stroke(lineColor, lineWidth: 1))
                Button {
                    searching = false
                    query = ""
                } label: {
                    Text("×").font(.system(size: 28)).frame(width: 40, height: 48)
                }
            }
            if !model.users.isEmpty {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(model.users) { user in
                            Button { openProfile(user.id) } label: {
                                HStack(spacing: 12) {
                                    Avatar(path: user.avatar, size: 54)
                                    VStack(alignment: .leading) {
                                        Text(user.name)
                                        Text("@" + user.username).foregroundColor(muted)
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 14).padding(.vertical, 8)
                                .background(surface, in: RoundedRectangle(cornerRadius: 18))
                            }
                            .buttonStyle(PressStyle())
                        }
                    }
                }
                .frame(maxHeight: 220)
            }
        }
    }

    private var composer: some View {
        VStack(spacing: 8) {
            TextField(t("today"), text: $draft, axis: .vertical)
                .lineLimit(3...7)
                .font(.system(size: 16))
                .padding(.top, 6)
            if !attachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(attachments) { item in
                            Image(uiImage: item.image).resizable().scaledToFill()
                                .frame(width: 78, height: 78)
                                .clipped()
                                .overlay(alignment: .topTrailing) {
                                    Button {
                                        attachments.removeAll { $0.id == item.id }
                                    } label: {
                                        Text("×").font(.system(size: 18, weight: .bold))
                                            .frame(width: 26, height: 26)
                                            .background(c(190, 35, 50))
                                    }
                                }
                        }
                    }
                }
            }
            HStack(spacing: 16) {
                PhotosPicker(selection: $picks, maxSelectionCount: max(1, 6 - attachments.count), matching: .images) {
                    Icon(name: "post_gallery_icon", size: 28)
                }
                .disabled(attachments.count >= 6)
                Button {
                    if UIImagePickerController.isSourceTypeAvailable(.camera) { showCamera = true }
                } label: {
                    Icon(name: "post_camera_icon", size: 28)
                }
                Spacer()
                Button {
                    Task { await send() }
                } label: {
                    Group {
                        if model.publishing { ProgressView().tint(.white) }
                        else { Text(t("share")).font(.system(size: 14, weight: .semibold)) }
                    }
                    .padding(.horizontal, 18)
                    .frame(height: 38)
                    .background(LinearGradient(colors: [accent, c(36, 176, 255)],
                                               startPoint: .leading, endPoint: .trailing), in: Capsule())
                }
                .buttonStyle(PressStyle())
                .disabled(model.publishing)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.078), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(glassStroke, lineWidth: 1))
    }

    private var composerToggle: some View {
        HStack {
            Spacer()
            Button {
                withAnimation(.easeOut(duration: 0.26)) { composerHidden.toggle() }
            } label: {
                Image(systemName: composerHidden ? "chevron.up" : "chevron.down")
                    .font(.system(size: 13, weight: .bold))
                    .frame(width: 36, height: 30)
                    .background(c(38, 42, 52), in: RoundedRectangle(cornerRadius: 18))
            }
        }
        .padding(.horizontal, 4)
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        let images = attachments.compactMap { jpeg($0.image) }
        if text.isEmpty && images.isEmpty { return }
        if await model.publish(text, images: images) {
            draft = ""
            attachments = []
        }
    }

    private var feed: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 10) {
                if model.posts.isEmpty {
                    if model.loading {
                        ProgressView().tint(accent2).padding(.top, 30)
                    } else {
                        Text(t("empty")).font(.system(size: 15)).foregroundColor(muted).padding(.vertical, 24)
                    }
                }
                ForEach(Array(model.posts.enumerated()), id: \.element.id) { index, post in
                    card(post).modifier(Appear(index: index))
                }
            }
            .padding(.bottom, 12)
        }
        .refreshable { await model.load() }
        // Aşağı sürüşəndə yazı paneli gizlənir, yuxarı çəkəndə qayıdır.
        .simultaneousGesture(DragGesture(minimumDistance: 18).onChanged { value in
            let dy = value.translation.height
            if dy < -18 && !composerHidden {
                withAnimation(.easeOut(duration: 0.26)) { composerHidden = true }
            } else if dy > 18 && composerHidden {
                withAnimation(.easeOut(duration: 0.26)) { composerHidden = false }
            }
        })
    }

    private func card(_ post: FeedPost) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { if post.userId > 0 { openProfile(post.userId) } } label: {
                HStack(spacing: 10) {
                    Avatar(path: post.avatar, size: 42)
                    Text(post.name + "  @" + post.username)
                        .font(.system(size: 15, weight: .bold))
                        .lineLimit(1)
                    if post.verified {
                        Image("ReelVerified").resizable().scaledToFit()
                            .frame(width: 16, height: 16).padding(.leading, -5)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !post.images.isEmpty {
                PostImages(paths: post.images) {
                    if !post.liked { Task { await model.like(post.id) } }
                }
                .padding(.top, 10).padding(.bottom, 4)
            }

            if !post.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(verbatim: post.content)
                    .font(.system(size: 16))
                    .textSelection(.enabled)
                    .padding(.vertical, 10)
            }

            actions(post)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.078), in: RoundedRectangle(cornerRadius: 22))
        .overlay(RoundedRectangle(cornerRadius: 22).stroke(glassStroke, lineWidth: 1))
    }

    private func count(_ value: Int) -> some View {
        Text(shortCount(value)).font(.system(size: 12, weight: .bold))
    }

    private func actions(_ post: FeedPost) -> some View {
        let link = "https://share.r2t.lat/p/\(post.id)"
        return HStack(spacing: 0) {
            Button { Task { await model.like(post.id) } } label: {
                HStack(spacing: 4) {
                    Icon(name: post.liked ? "sn_heart_fill" : "sn_heart")
                        .scaleEffect(post.liked ? 1.1 : 1)
                        .animation(.spring(response: 0.25, dampingFraction: 0.4), value: post.liked)
                    count(post.likes)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            Button { openComments(post.raw) } label: {
                HStack(spacing: 4) {
                    Icon(name: "sn_comment")
                    count(post.comments)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            Button { Task { await model.repost(post.id) } } label: {
                HStack(spacing: 4) {
                    Icon(name: post.reposted ? "ic_repost_blue" : "ic_repost_white", size: 44)
                    count(post.reposts)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
            }
            ShareLink(item: link) {
                ShareGlyph()
                    .stroke(Color.white, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(width: 30, height: 30)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            Menu {
                Button(t("copy")) {
                    UIPasteboard.general.string = link
                    model.message = t("copied")
                }
                if post.userId == ownId {
                    Button(t("delete"), role: .destructive) {
                        deleteID = post.id
                        askDelete = true
                    }
                }
            } label: {
                Text("⋮").font(.system(size: 27)).frame(width: 40, height: 44)
            }
        }
        .buttonStyle(PressStyle())
    }
}

private struct PostImages: View {
    let paths: [String]
    let onDoubleTap: () -> Void
    @State private var page = 0

    var body: some View {
        VStack(spacing: 8) {
            TabView(selection: $page) {
                ForEach(Array(paths.enumerated()), id: \.offset) { index, path in
                    GeometryReader { geo in
                        AsyncImage(url: mediaURL(path)) { image in
                            image.resizable().scaledToFill()
                        } placeholder: {
                            c(20, 25, 35)
                        }
                        .frame(width: geo.size.width, height: geo.size.height)
                        .clipped()
                    }
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2, perform: onDoubleTap)
                    .tag(index)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .frame(height: paths.count > 1 ? 256 : 280)
            .background(c(20, 25, 35))
            if paths.count > 1 {
                HStack(spacing: 8) {
                    ForEach(paths.indices, id: \.self) { i in
                        Circle().fill(i == page ? accent2 : muted.opacity(0.4)).frame(width: 7, height: 7)
                    }
                }
            }
        }
    }
}
