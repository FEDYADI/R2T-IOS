// R2T Video bölməsi. Android-dəki ReelsActivity.java-nın iOS qarşılığı.
import SwiftUI
import UIKit
import AVFoundation
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers

private func rgb(_ r: Int, _ g: Int, _ b: Int) -> Color {
    Color(red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255)
}
private let reelsBackground = rgb(5, 8, 15)
private let reelsCyan = rgb(66, 217, 255)
private let reelsMuted = rgb(143, 153, 171)
private let reelsGradient = LinearGradient(
    colors: [rgb(47, 123, 255), rgb(34, 211, 255)],
    startPoint: .topLeading, endPoint: .bottomTrailing)

private func number(_ value: Any?) -> Int {
    if let n = value as? NSNumber { return n.intValue }
    if let s = value as? String { return Int(s) ?? 0 }
    return 0
}

// MARK: - Modellər

struct Reel: Identifiable {
    let id: Int
    let userId: Int
    let file: String
    let caption: String
    let username: String
    let avatar: String
    let verified: Bool
    let views: Int
    var likes: Int
    var comments: Int
    var liked: Bool
    var following: Bool
    let mine: Bool

    init(_ o: [String: Any]) {
        id = number(o["id"])
        userId = number(o["user_id"])
        file = o["file"] as? String ?? ""
        caption = o["caption"] as? String ?? ""
        username = o["username"] as? String ?? ""
        avatar = o["avatar"] as? String ?? ""
        verified = number(o["verified"]) == 1
        views = number(o["views"])
        likes = number(o["likes"])
        comments = number(o["comments"])
        liked = number(o["liked"]) == 1
        following = number(o["following"]) == 1
        mine = number(o["mine"]) == 1
    }
}

struct ReelComment: Identifiable {
    let id: Int
    let userId: Int
    let parentId: Int
    let text: String
    let username: String
    let avatar: String
    let verified: Bool
    let mine: Bool
    var likes: Int
    var liked: Bool

    init(_ o: [String: Any]) {
        id = number(o["id"])
        userId = number(o["user_id"])
        parentId = number(o["parent_id"])
        text = o["text"] as? String ?? ""
        username = o["username"] as? String ?? "İstifadəçi"
        avatar = o["avatar"] as? String ?? ""
        verified = number(o["verified"]) == 1
        mine = number(o["mine"]) == 1
        likes = number(o["likes"])
        liked = number(o["liked"]) == 1
    }
}

// MARK: - Server

private struct ReelsError: LocalizedError {
    let errorDescription: String?
}

private enum ReelsAPI {
    static func request(_ method: String, _ path: String) throws -> URLRequest {
        guard let url = URL(string: R2TAPI.baseURL.absoluteString + path) else {
            throw ReelsError(errorDescription: "Bağlantı xətası")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.timeoutInterval = 60
        request.setValue("Bearer " + (R2TAPI.loadToken() ?? ""), forHTTPHeaderField: "Authorization")
        return request
    }

    static func decode(_ data: Data, _ response: URLResponse) throws -> [String: Any] {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode), let result = json else {
            throw ReelsError(errorDescription: json?["error"] as? String ?? "Bağlantı xətası")
        }
        return result
    }

    static func call(_ method: String, _ path: String, _ body: [String: Any]? = nil) async throws -> [String: Any] {
        var request = try request(method, path)
        if let body = body {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        return try decode(data, response)
    }

    static func imageURL(_ path: String) -> URL? {
        let value = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty { return nil }
        if value.hasPrefix("http") { return URL(string: value) }
        return URL(string: R2TAPI.baseURL.absoluteString + (value.hasPrefix("/") ? value : "/" + value))
    }
}

private final class UploadProgress: NSObject, URLSessionTaskDelegate {
    let update: (Int) -> Void
    init(_ update: @escaping (Int) -> Void) { self.update = update }
    func urlSession(_ session: URLSession, task: URLSessionTask, didSendBodyData bytesSent: Int64,
                    totalBytesSent: Int64, totalBytesExpectedToSend: Int64) {
        guard totalBytesExpectedToSend > 0 else { return }
        update(Int(totalBytesSent * 100 / totalBytesExpectedToSend))
    }
}

struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

// MARK: - Vəziyyət

@MainActor
final class ReelsModel: ObservableObject {
    @Published var items: [Reel] = []
    @Published var index = 0
    @Published var status = "Yüklənir…"
    @Published var toast = ""

    let player = AVPlayer()
    private var loading = false
    private var active = true
    private var playingId = 0
    private var loopObserver: NSObjectProtocol?
    private var toastTask: Task<Void, Never>?

    init() {
        loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: nil, queue: .main
        ) { [weak self] note in
            let ended = note.object as? AVPlayerItem
            Task { @MainActor in
                guard let self = self, ended === self.player.currentItem else { return }
                await self.player.seek(to: .zero)
                if self.active { self.player.play() }
            }
        }
    }

    deinit {
        if let observer = loopObserver { NotificationCenter.default.removeObserver(observer) }
    }

    func show(_ message: String) {
        toast = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            if !Task.isCancelled { toast = "" }
        }
    }

    func load(reset: Bool) async {
        if loading { return }
        loading = true
        defer { loading = false }
        let before = reset ? 0 : (items.last?.id ?? 0)
        do {
            let result = try await ReelsAPI.call("GET", "/api/reels?before=\(before)&id=0")
            let list = (result["reels"] as? [[String: Any]] ?? []).map(Reel.init)
            if reset {
                stop()
                items = list
                index = 0
                play()
            } else {
                items.append(contentsOf: list)
            }
            status = items.isEmpty ? "Hələ video yoxdur" : ""
        } catch {
            status = "Yüklənmədi"
            show(error.localizedDescription)
        }
    }

    func move(to newIndex: Int) {
        guard items.indices.contains(newIndex), newIndex != index else { return }
        index = newIndex
        play()
        if newIndex >= items.count - 3 { Task { await load(reset: false) } }
    }

    func play() {
        guard active, items.indices.contains(index) else { return }
        let reel = items[index]
        if playingId == reel.id {
            player.play()
            return
        }
        guard let url = ReelsAPI.imageURL("/uploads/reels/" + reel.file) else { return }
        playingId = reel.id
        player.replaceCurrentItem(with: AVPlayerItem(url: url))
        player.play()
        Task { _ = try? await ReelsAPI.call("POST", "/api/reels/\(reel.id)/view", [:]) }
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        playingId = 0
    }

    func setActive(_ value: Bool) {
        active = value
        if value { play() } else { player.pause() }
    }

    func togglePause() {
        if player.timeControlStatus == .paused { player.play() } else { player.pause() }
    }

    private func update(_ id: Int, _ change: (inout Reel) -> Void) {
        if let i = items.firstIndex(where: { $0.id == id }) { change(&items[i]) }
    }

    func like(_ reel: Reel, _ liked: Bool) async {
        guard let current = items.first(where: { $0.id == reel.id }), current.liked != liked else { return }
        do {
            _ = try await ReelsAPI.call("POST", "/api/reels/\(reel.id)/like", ["liked": liked])
            update(reel.id) { item in
                if item.liked != liked {
                    item.liked = liked
                    item.likes += liked ? 1 : -1
                }
            }
        } catch { show(error.localizedDescription) }
    }

    func follow(_ reel: Reel) async {
        let now = !reel.following
        do {
            _ = try await ReelsAPI.call(now ? "POST" : "DELETE", "/api/follow/\(reel.userId)", now ? [:] : nil)
            for i in items.indices where items[i].userId == reel.userId { items[i].following = now }
        } catch { show(error.localizedDescription) }
    }

    func addedComment(_ id: Int) {
        update(id) { $0.comments += 1 }
    }

    func deleteOrReport(_ reel: Reel) async {
        do {
            if reel.mine {
                _ = try await ReelsAPI.call("DELETE", "/api/reels/\(reel.id)")
                await load(reset: true)
            } else {
                _ = try await ReelsAPI.call("POST", "/api/reels/\(reel.id)/report", [:])
                show("Şikayət göndərildi")
            }
        } catch { show(error.localizedDescription) }
    }

    func upload(_ source: URL, caption: String) async {
        status = "Yüklənir…"
        let output = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".mp4")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: output)
        }
        do {
            // iPhone videosu MOV/HEVC olur; Android-də də açılsın deyə MP4 (H.264) edilir.
            guard let export = AVAssetExportSession(asset: AVURLAsset(url: source),
                                                    presetName: AVAssetExportPreset1280x720) else {
                throw ReelsError(errorDescription: "Video açılmadı")
            }
            export.outputURL = output
            export.outputFileType = .mp4
            export.shouldOptimizeForNetworkUse = true
            await export.export()
            guard export.status == .completed else { throw ReelsError(errorDescription: "Video açılmadı") }

            let boundary = "R2T-" + UUID().uuidString
            var body = Data()
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"caption\"\r\n\r\n\(caption)\r\n".utf8))
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"video\"; filename=\"video.mp4\"\r\nContent-Type: video/mp4\r\n\r\n".utf8))
            body.append(try Data(contentsOf: output))
            body.append(Data("\r\n--\(boundary)--\r\n".utf8))

            var request = try ReelsAPI.request("POST", "/api/reels")
            request.timeoutInterval = 180
            request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            let progress = UploadProgress { [weak self] percent in
                Task { @MainActor in
                    if self?.status.hasPrefix("Yüklənir") == true { self?.status = "Yüklənir \(percent)%" }
                }
            }
            let (data, response) = try await URLSession.shared.upload(for: request, from: body, delegate: progress)
            _ = try ReelsAPI.decode(data, response)
            status = ""
            show("Video paylaşıldı")
            await load(reset: true)
        } catch {
            status = ""
            show(error.localizedDescription)
        }
    }
}

// MARK: - Köməkçi görünüşlər

private struct PlayerView: UIViewRepresentable {
    let player: AVPlayer

    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }

    func makeUIView(context: Context) -> Surface {
        let view = Surface()
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }

    func updateUIView(_ view: Surface, context: Context) {
        view.playerLayer.player = player
    }
}

private struct ReelAvatar: View {
    let path: String
    let size: CGFloat

    var body: some View {
        AsyncImage(url: ReelsAPI.imageURL(path)) { image in
            image.resizable().scaledToFill()
        } placeholder: {
            Image("ReelDefaultAvatar").resizable().scaledToFill()
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

private struct VerifiedBadge: View {
    var body: some View {
        Image("ReelVerified").resizable().scaledToFit().frame(width: 16, height: 16)
    }
}

private struct ReelIcon: View {
    let name: String
    var size: CGFloat = 32

    var body: some View {
        Image(name).resizable().scaledToFit().frame(width: size, height: size)
    }
}

private struct SideButton: View {
    let icon: String
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 5) {
                ReelIcon(name: icon)
                Text(title).font(.system(size: 12, weight: .bold)).foregroundColor(.white)
            }
            .shadow(color: .black, radius: 3, y: 1)
            .frame(minWidth: 54, minHeight: 52)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Əsas ekran

struct ReelsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var model = ReelsModel()

    @State private var drag: CGFloat = 0
    @State private var introVisible = true
    @State private var logoShown = false
    @State private var logoTurned = false
    @State private var picked: PhotosPickerItem?
    @State private var movie: PickedMovie?
    @State private var caption = ""
    @State private var askCaption = false
    @State private var commentsFor: Reel?
    @State private var moreFor: Reel?
    @State private var askMore = false

    var body: some View {
        ZStack {
            reelsBackground.ignoresSafeArea()
            pager.ignoresSafeArea()

            VStack {
                LinearGradient(colors: [.black.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 150)
                Spacer()
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            if !model.status.isEmpty {
                Text(model.status).font(.system(size: 14)).foregroundColor(.white)
                    .padding(.horizontal, 18).padding(.vertical, 12)
                    .allowsHitTesting(false)
            }

            VStack {
                topBar
                Spacer()
                if !model.toast.isEmpty {
                    Text(model.toast).font(.system(size: 14)).foregroundColor(.white)
                        .padding(.horizontal, 18).padding(.vertical, 11)
                        .background(Color.black.opacity(0.85), in: Capsule())
                        .padding(.bottom, 110)
                }
            }

            if introVisible { intro }
        }
        .statusBarHidden(true)
        .preferredColorScheme(.dark)
        .task { await start() }
        .onAppear {
            try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
            try? AVAudioSession.sharedInstance().setActive(true)
            UIApplication.shared.isIdleTimerDisabled = true
        }
        .onDisappear {
            model.stop()
            UIApplication.shared.isIdleTimerDisabled = false
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        .onChange(of: scenePhase) { phase in model.setActive(phase == .active) }
        .onChange(of: picked) { item in
            guard let item = item else { return }
            Task {
                if let result = try? await item.loadTransferable(type: PickedMovie.self) {
                    movie = result
                    caption = ""
                    askCaption = true
                } else {
                    model.show("Video açılmadı")
                }
                picked = nil
            }
        }
        .alert("Açıqlama", isPresented: $askCaption) {
            TextField("Açıqlama", text: $caption)
            Button("Ləğv et", role: .cancel) { movie = nil }
            Button("Paylaş") {
                if let url = movie?.url {
                    let text = caption
                    Task { await model.upload(url, caption: text) }
                }
                movie = nil
            }
        }
        .alert(moreFor?.mine == true ? "Video silinsin?" : "Video şikayət edilsin?", isPresented: $askMore) {
            Button("Xeyr", role: .cancel) {}
            Button("Bəli") {
                if let reel = moreFor { Task { await model.deleteOrReport(reel) } }
            }
        }
        .sheet(item: $commentsFor) { reel in
            ReelCommentsView(reel: reel) { model.addedComment(reel.id) }
                .presentationDetents([.fraction(0.65), .large])
                .preferredColorScheme(.dark)
        }
    }

    private var topBar: some View {
        HStack(spacing: 8) {
            Button { dismiss() } label: {
                Text("‹").font(.system(size: 30, weight: .bold)).frame(width: 48, height: 44)
            }
            Text("R2T  /  REELS").font(.system(size: 13, weight: .bold)).foregroundColor(reelsCyan)
            Spacer()
            PhotosPicker(selection: $picked, matching: .videos) {
                Text("＋ Paylaş").font(.system(size: 13, weight: .bold)).frame(height: 44)
            }
        }
        .foregroundColor(.white)
        .padding(.horizontal, 12)
        .padding(.top, 12)
    }

    private var intro: some View {
        ZStack {
            reelsBackground.ignoresSafeArea()
            Image("R2TLogo").resizable().scaledToFit()
                .frame(width: 150, height: 150)
                .opacity(logoShown ? 1 : 0)
                .scaleEffect(logoShown ? 1 : 0.65)
                .rotationEffect(.degrees(logoTurned ? 360 : 0))
        }
        .transition(.opacity)
    }

    private func start() async {
        guard introVisible else { return }
        withAnimation(.easeInOut(duration: 0.65)) { logoShown = true }
        try? await Task.sleep(nanoseconds: 650_000_000)
        withAnimation(.easeInOut(duration: 0.55)) { logoTurned = true }
        try? await Task.sleep(nanoseconds: 550_000_000)
        withAnimation(.easeOut(duration: 0.25)) { introVisible = false }
        await model.load(reset: true)
    }

    private var pager: some View {
        GeometryReader { geo in
            let height = max(geo.size.height, 1)
            ZStack {
                ForEach(Array(model.items.enumerated()), id: \.element.id) { position, reel in
                    if abs(position - model.index) <= 1 {
                        let distance = min(1, abs(CGFloat(position - model.index) + drag / height))
                        page(reel, current: position == model.index, safe: geo.safeAreaInsets)
                            .frame(width: geo.size.width, height: height)
                            .opacity(1 - Double(distance) * 0.18)
                            .scaleEffect(1 - distance * 0.025)
                            .offset(y: CGFloat(position - model.index) * height + drag)
                    }
                }
            }
            .frame(width: geo.size.width, height: height)
            .clipped()
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 15)
                    .onChanged { value in drag = value.translation.height }
                    .onEnded { value in
                        let end = value.predictedEndTranslation.height
                        var next = model.index
                        if end < -height / 3 { next += 1 }
                        if end > height / 3 { next -= 1 }
                        withAnimation(.easeOut(duration: 0.25)) {
                            model.move(to: next)
                            drag = 0
                        }
                    }
            )
        }
    }

    private func page(_ reel: Reel, current: Bool, safe: EdgeInsets) -> some View {
        ZStack(alignment: .bottom) {
            ZStack {
                reelsBackground
                if current { PlayerView(player: model.player) }
                // Toxunuş qatı: bir dəfə — dayandır, iki dəfə — bəyən.
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(count: 2) { Task { await model.like(reel, true) } }
                    .onTapGesture { model.togglePause() }
            }

            HStack(alignment: .bottom, spacing: 8) {
                HStack(spacing: 10) {
                    ReelAvatar(path: reel.avatar, size: 42)
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 4) {
                            Text("@" + reel.username)
                            if reel.verified { VerifiedBadge() }
                        }
                        if !reel.caption.isEmpty { Text(reel.caption).lineLimit(3) }
                        HStack(spacing: 5) {
                            ReelIcon(name: "r2t_ic_eye", size: 16)
                            Text("\(reel.views) baxış")
                        }
                    }
                    .font(.system(size: 14))
                    .foregroundColor(.white)
                    .frame(maxWidth: 220, alignment: .leading)
                }
                .shadow(color: .black, radius: 3, y: 1)
                .padding(.bottom, 4)

                Spacer(minLength: 0)

                VStack(spacing: 2) {
                    if !reel.mine {
                        SideButton(icon: "r2t_ic_follow", title: reel.following ? "İzlənir" : "İzlə") {
                            Task { await model.follow(reel) }
                        }
                    }
                    SideButton(icon: reel.liked ? "r2t_ic_heart_fill" : "r2t_ic_heart", title: "\(reel.likes)") {
                        Task { await model.like(reel, !reel.liked) }
                    }
                    SideButton(icon: "r2t_ic_comment", title: "\(reel.comments)") { commentsFor = reel }
                    SideButton(icon: "r2t_ic_share", title: "Paylaş") {
                        UIPasteboard.general.string = "https://share.r2t.lat/v/\(reel.id)"
                        model.show("Link kopyalandı")
                    }
                    SideButton(icon: "r2t_ic_more", title: "Daha çox") {
                        moreFor = reel
                        askMore = true
                    }
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.bottom, max(safe.bottom, 34))
        }
    }
}

// MARK: - Şərhlər

private struct CommentProfile {
    let userId: Int
    var name = ""
    var username = ""
    var bio = ""
    var avatar = ""
    var followers = "…"
    var following = "…"
    var posts = "…"
    var reels = "…"
}

struct ReelCommentsView: View {
    let reel: Reel
    let onAdded: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var comments: [ReelComment] = []
    @State private var loaded = false
    @State private var input = ""
    @State private var replyTo: ReelComment?
    @State private var deleting: ReelComment?
    @State private var profile: CommentProfile?
    @State private var sending = false
    @State private var error = ""
    @FocusState private var focused: Bool

    private var threads: [ReelComment] {
        comments.filter { $0.parentId == 0 }.flatMap { parent in
            [parent] + comments.filter { $0.parentId == parent.id }
        }
    }

    var body: some View {
        ZStack {
            LinearGradient(colors: [rgb(17, 23, 38), rgb(10, 14, 24)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Capsule().fill(rgb(78, 88, 108)).frame(width: 44, height: 4).padding(.vertical, 11)
                header
                Rectangle().fill(rgb(30, 38, 55)).frame(height: 1)
                ScrollView(showsIndicators: false) {
                    if loaded && comments.isEmpty {
                        VStack(spacing: 4) {
                            Text("Hələ şərh yoxdur").font(.system(size: 17, weight: .bold))
                            Text("İlk şərhi sən yaz!").font(.system(size: 13)).foregroundColor(reelsMuted)
                        }
                        .padding(.vertical, 44)
                        .frame(maxWidth: .infinity)
                    } else {
                        LazyVStack(spacing: 8) {
                            ForEach(threads) { card($0) }
                        }
                        .padding(.vertical, 14)
                    }
                }
                if !error.isEmpty {
                    Text(error).font(.system(size: 12)).foregroundColor(rgb(255, 105, 125))
                }
                if let reply = replyTo {
                    Button {
                        replyTo = nil
                    } label: {
                        Text("@\(reply.username) istifadəçisinə cavab yazırsan  ·  Ləğv et")
                            .font(.system(size: 12)).foregroundColor(reelsCyan)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                    }
                }
                composer
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            if let comment = deleting { deletePanel(comment) }
            if let value = profile { profilePanel(value) }
        }
        .foregroundColor(.white)
        .task { await reload() }
    }

    private var header: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(reelsGradient)
                ReelIcon(name: "r2t_cm_ic_comments", size: 22)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text("Şərhlər").font(.system(size: 19, weight: .bold))
                Text("\(loaded ? comments.count : reel.comments) şərh")
                    .font(.system(size: 12)).foregroundColor(reelsMuted)
            }
            Spacer()
            Button { dismiss() } label: {
                ZStack {
                    Circle().fill(rgb(29, 37, 54))
                    ReelIcon(name: "r2t_cm_ic_close", size: 18)
                }
                .frame(width: 40, height: 40)
            }
        }
        .padding(.top, 2)
        .padding(.bottom, 14)
    }

    private var composer: some View {
        HStack(spacing: 6) {
            TextField(replyTo == nil ? "Şərh yaz..." : "Cavab yaz...", text: $input)
                .font(.system(size: 14))
                .focused($focused)
                .padding(.horizontal, 8)
                .frame(height: 44)
                .submitLabel(.send)
                .onSubmit { Task { await send() } }
            Button { Task { await send() } } label: {
                ZStack {
                    Circle().fill(reelsGradient)
                    ReelIcon(name: "r2t_cm_ic_send", size: 20)
                }
                .frame(width: 44, height: 44)
            }
            .disabled(sending)
        }
        .padding(6)
        .background(rgb(23, 29, 43), in: Capsule())
        .overlay(Capsule().stroke(rgb(45, 55, 76), lineWidth: 1))
        .padding(.top, 6)
    }

    private func card(_ c: ReelComment) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { Task { await openProfile(c) } } label: {
                HStack(spacing: 9) {
                    ReelAvatar(path: c.avatar, size: 38)
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(spacing: 4) {
                            Text("@" + c.username).font(.system(size: 14, weight: .bold))
                            if c.verified { VerifiedBadge() }
                        }
                        Text("İndi").font(.system(size: 11)).foregroundColor(rgb(125, 136, 158))
                    }
                    Spacer()
                }
            }
            .buttonStyle(.plain)
            Text(c.text).font(.system(size: 14)).foregroundColor(rgb(236, 240, 249))
                .padding(.leading, 47).padding(.top, 7).padding(.bottom, 5)
            HStack(spacing: 20) {
                Button { Task { await like(c) } } label: {
                    HStack(spacing: 5) {
                        Image("r2t_cm_ic_heart").renderingMode(.template).resizable().scaledToFit()
                            .frame(width: 24, height: 24)
                            .foregroundColor(c.liked ? rgb(255, 80, 120) : rgb(160, 173, 195))
                        Text("\(c.likes)")
                    }
                }
                if c.parentId == 0 {
                    Button("Cavabla") {
                        replyTo = c
                        focused = true
                    }
                    .foregroundColor(rgb(66, 190, 255))
                }
                if c.mine {
                    Button("Sil") { deleting = c }.foregroundColor(rgb(255, 105, 125))
                }
            }
            .font(.system(size: 12))
            .buttonStyle(.plain)
            .padding(.leading, 47)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(colors: [rgb(27, 34, 51), rgb(20, 26, 40)], startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).stroke(rgb(41, 51, 72), lineWidth: 1))
        .padding(.leading, c.parentId == 0 ? 0 : 34)
    }

    private func panel<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        let inner = content()
        return ZStack {
            Color.black.opacity(0.6).ignoresSafeArea()
                .onTapGesture {
                    deleting = nil
                    profile = nil
                }
            VStack(spacing: 12) { inner }
                .padding(22)
                .frame(maxWidth: 340)
                .background(rgb(20, 27, 43), in: RoundedRectangle(cornerRadius: 24))
                .overlay(RoundedRectangle(cornerRadius: 24).stroke(rgb(48, 65, 91), lineWidth: 1))
                .padding(20)
        }
    }

    private func wideButton(_ title: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.system(size: 13, weight: .bold))
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(color, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
    }

    private func deletePanel(_ c: ReelComment) -> some View {
        panel {
            Text("Şərh silinsin?").font(.system(size: 18, weight: .bold))
            Text("Bu şərh və ona verilmiş cavablar silinəcək.")
                .font(.system(size: 13)).foregroundColor(rgb(157, 170, 192))
                .multilineTextAlignment(.center)
            HStack(spacing: 10) {
                wideButton("Ləğv et", rgb(36, 46, 65)) { deleting = nil }
                wideButton("Sil", rgb(205, 60, 90)) {
                    deleting = nil
                    Task { await remove(c) }
                }
            }
        }
    }

    private func profilePanel(_ p: CommentProfile) -> some View {
        panel {
            ReelAvatar(path: p.avatar, size: 80)
            Text(p.name).font(.system(size: 19, weight: .bold))
            Text("@" + p.username).font(.system(size: 13)).foregroundColor(rgb(66, 190, 255))
            if !p.bio.isEmpty {
                Text(p.bio).font(.system(size: 13)).foregroundColor(rgb(170, 184, 205))
                    .multilineTextAlignment(.center)
            }
            Rectangle().fill(rgb(43, 55, 75)).frame(height: 1)
            HStack {
                stat(p.followers, "İzləyici")
                stat(p.following, "İzləyir")
                stat(p.posts, "Paylaşım")
                stat(p.reels, "Video")
            }
            wideButton("Tam profili göstər", rgb(35, 119, 220)) {
                if p.username.range(of: "^[A-Za-z0-9_]{3,24}$", options: .regularExpression) != nil,
                   let url = URL(string: "https://r2t.lat/@" + p.username) {
                    openURL(url)
                }
            }
            Button("Bağla") { profile = nil }.font(.system(size: 13)).foregroundColor(rgb(150, 165, 187))
        }
    }

    private func stat(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 17, weight: .bold))
            Text(label).font(.system(size: 10)).foregroundColor(rgb(145, 160, 183))
        }
        .frame(maxWidth: .infinity)
    }

    private func reload() async {
        do {
            let result = try await ReelsAPI.call("GET", "/api/reels/\(reel.id)/comments")
            comments = (result["comments"] as? [[String: Any]] ?? []).map(ReelComment.init)
            loaded = true
        } catch { self.error = error.localizedDescription }
    }

    private func send() async {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if sending || value.isEmpty { return }
        sending = true
        defer { sending = false }
        let parent = replyTo?.id ?? 0
        var body: [String: Any] = ["text": value]
        if parent > 0 { body["parent_id"] = parent }
        do {
            _ = try await ReelsAPI.call("POST", "/api/reels/\(reel.id)/comments", body)
            if parent == 0 { onAdded() }
            replyTo = nil
            input = ""
            error = ""
            await reload()
        } catch { self.error = "Şərh göndərilmədi" }
    }

    private func like(_ c: ReelComment) async {
        do {
            _ = try await ReelsAPI.call("POST", "/api/reel-comments/\(c.id)/like", ["liked": !c.liked])
            await reload()
        } catch { self.error = error.localizedDescription }
    }

    private func remove(_ c: ReelComment) async {
        do {
            _ = try await ReelsAPI.call("DELETE", "/api/reel-comments/\(c.id)")
            await reload()
        } catch { self.error = error.localizedDescription }
    }

    private func openProfile(_ c: ReelComment) async {
        guard c.userId > 0 else { return }
        do {
            let user = try await ReelsAPI.call("GET", "/api/users/\(c.userId)")
            var value = CommentProfile(userId: c.userId)
            value.username = user["username"] as? String ?? ""
            value.name = user["name"] as? String ?? value.username
            value.bio = user["bio"] as? String ?? ""
            value.avatar = user["avatar"] as? String ?? ""
            profile = value
        } catch {
            self.error = error.localizedDescription
            return
        }
        let id = c.userId
        if let r = try? await ReelsAPI.call("GET", "/api/followers/\(id)"), profile?.userId == id {
            profile?.followers = "\(number(r["count"]))"
        }
        if let r = try? await ReelsAPI.call("GET", "/api/following-list/\(id)"), profile?.userId == id {
            profile?.following = (r["hidden"] as? Bool ?? false) ? "Gizli" : "\(number(r["count"]))"
        }
        if let r = try? await ReelsAPI.call("GET", "/api/users/\(id)/profile-posts"), profile?.userId == id {
            profile?.posts = "\((r["posts"] as? [Any])?.count ?? 0)"
        }
        if let r = try? await ReelsAPI.call("GET", "/api/users/\(id)/reels-count"), profile?.userId == id {
            profile?.reels = "\(number(r["count"]))"
        }
    }
}
