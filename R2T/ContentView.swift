import SwiftUI
import UIKit

struct ContentView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isLoading = false
    @State private var statusMessage = ""
    @State private var isLoggedIn = false
    @State private var currentUser: [String: Any] = [:]

    @State private var selectedTab = 0
    @State private var messages: [[String: Any]] = []
    @State private var posts: [[String: Any]] = []
    @State private var postText = ""
    @State private var postBusy = false
    @State private var commentPost: [String: Any]? = nil
    @State private var comments: [[String: Any]] = []
    @State private var commentText = ""
    @State private var messageText = ""
    @State private var chatLoading = false
    @State private var sending = false
    @State private var chatError = ""

    private let background = Color(red: 7/255, green: 12/255, blue: 30/255)
    private let panel = Color(red: 15/255, green: 23/255, blue: 43/255)
    private let neonBlue = Color(red: 70/255, green: 170/255, blue: 255/255)

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            if isLoggedIn {
                appView
            } else {
                loginView
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(.dark)
        .task {
            if R2TAPI.loadToken() != nil {
                await restoreSession()
            }
        }
    }

    private var loginView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 10) {
                    Image("R2TLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100, height: 100)

                    Text("Sosial dünya səninlə")
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.7))

                    Text("Hər kəslə əlaqə qur! 💙")
                        .foregroundStyle(.white.opacity(0.8))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 28)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 26))
                .overlay {
                    RoundedRectangle(cornerRadius: 26)
                        .stroke(neonBlue.opacity(0.7), lineWidth: 1)
                }

                Text("Xoş gəlmisən!")
                    .font(.system(size: 28, weight: .bold))

                Text("Hesabına daxil olmaq üçün məlumatlarını yaz.")
                    .foregroundStyle(.white.opacity(0.65))

                VStack(alignment: .leading, spacing: 9) {
                    fieldLabel("E-POÇT")
                    TextField("E-poçt ünvanın", text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .loginField(neonBlue)

                    fieldLabel("ŞİFRƏ")
                        .padding(.top, 8)

                    Group {
                        if showPassword {
                            TextField("Şifrən", text: $password)
                        } else {
                            SecureField("Şifrən", text: $password)
                        }
                    }
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .loginField(neonBlue)

                    Toggle("Şifrəni göstər", isOn: $showPassword)
                        .tint(neonBlue)
                }

                Button {
                    Task { await login() }
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text("DAXİL OL")
                                .fontWeight(.bold)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 17)
                    .background(
                        LinearGradient(
                            colors: [.blue, Color(red: 0.25, green: 0.1, blue: 0.55)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                }
                .disabled(isLoading)

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }

                Text("Qeydiyyat növbəti mərhələdə əlavə ediləcək.")
                    .font(.footnote)
                    .foregroundStyle(neonBlue)
                    .frame(maxWidth: .infinity)
            }
            .padding(22)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
    }

    private var appView: some View {
        VStack(spacing: 0) {
            if selectedTab == 0 {
                postFeedView
            } else if selectedTab == 1 {
                messagesPlaceholder
            } else {
                profileView
            }

            HStack(spacing: 0) {
                tabButton("house.fill", title: "Ana səhifə", tab: 0)
                tabButton("bubble.left.and.bubble.right.fill", title: "Söhbətlər", tab: 1)
                tabButton("person.crop.circle.fill", title: "Profil", tab: 2)
            }
            .padding(.top, 11)
            .padding(.bottom, 5)
            .background(panel)
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(.white.opacity(0.08))
                    .frame(height: 1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var postFeedView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image("R2TLogo")
                    .resizable().scaledToFit()
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 3) {
                    Text("R2T")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(neonBlue)
                    Text("Sosial dünya səninlə")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Button {
                    Task { await loadPosts() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(neonBlue)
                        .padding(11)
                        .background(panel)
                        .clipShape(Circle())
                }
                Button {
                    selectedTab = 2
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 27))
                        .foregroundStyle(neonBlue)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 11)

            Rectangle().fill(.white.opacity(0.09)).frame(height: 1)

            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(neonBlue.opacity(0.18)).frame(width: 39, height: 39)
                    Image(systemName: "person.fill").foregroundStyle(neonBlue)
                }
                TextField("Nə düşünürsən?", text: $postText, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                Button {
                    Task { await publishPost() }
                } label: {
                    if postBusy {
                        ProgressView().tint(.white)
                    } else {
                        Image(systemName: "paperplane.fill")
                    }
                }
                .frame(width: 42, height: 42)
                .background(neonBlue)
                .foregroundStyle(.white)
                .clipShape(Circle())
                .disabled(postBusy || postText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(12)

            if !chatError.isEmpty {
                Text(chatError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 12)
            }

            if posts.isEmpty {
                Spacer()
                if chatLoading {
                    ProgressView("Paylaşımlar yüklənir…").tint(neonBlue)
                } else {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 40))
                        .foregroundStyle(neonBlue)
                    Text("Hələ paylaşım yoxdur")
                        .font(.headline)
                        .padding(.top, 8)
                    Text("İlk postu sən paylaş!")
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 1) {
                        ForEach(Array(posts.enumerated()), id: \.offset) { index, post in
                            postCard(post, index: index)
                            Rectangle()
                                .fill(.white.opacity(0.08))
                                .frame(height: 1)
                        }
                    }
                }
                .refreshable { await loadPosts() }
            }
        }
        .task {
            if posts.isEmpty { await loadPosts() }
        }
        .sheet(item: Binding(
            get: { commentPost.flatMap { PostSheetItem(post: $0) } },
            set: { commentPost = $0?.post }
        )) { item in
            commentsSheet(post: item.post)
                .preferredColorScheme(.dark)
        }
    }

    private struct PostSheetItem: Identifiable {
        let post: [String: Any]
        var id: Int { post["id"] as? Int ?? 0 }
    }

    private func postCard(_ post: [String: Any], index: Int) -> some View {
        let name = post["name"] as? String ?? post["username"] as? String ?? "R2T istifadəçisi"
        let username = post["username"] as? String ?? "user"
        let content = post["content"] as? String ?? ""
        let verified = post["verified"] as? Bool ?? false
        let liked = post["liked"] as? Bool ?? false
        let reposted = post["reposted"] as? Bool ?? false
        let id = post["id"] as? Int ?? 0

        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                ZStack {
                    Circle().fill(neonBlue.opacity(0.18)).frame(width: 43, height: 43)
                    Text(String(name.prefix(1)).uppercased())
                        .font(.headline)
                        .foregroundStyle(neonBlue)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(name).font(.system(size: 14, weight: .bold))
                        if verified {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(neonBlue)
                                .font(.system(size: 12))
                        }
                    }
                    Text("@\(username)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.5))
                }
                Spacer()
                Menu {
                    ShareLink(item: "https://share.r2t.lat/p/\(id)") {
                        Label("Paylaş", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        UIPasteboard.general.string = "https://share.r2t.lat/p/\(id)"
                    } label: {
                        Label("Linki kopyala", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(8)
                }
            }

            Text(content)
                .font(.system(size: 16))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                Button {
                    Task { await toggleLike(id: id, index: index) }
                } label: {
                    Label("\(post["likes"] as? Int ?? 0)", systemImage: liked ? "heart.fill" : "heart")
                        .foregroundStyle(liked ? .red : .white.opacity(0.8))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                Button {
                    commentPost = post
                    Task { await loadComments(id: id) }
                } label: {
                    Label("\(post["comments"] as? Int ?? 0)", systemImage: "bubble.right")
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
                Button {
                    Task { await toggleRepost(id: id, index: index) }
                } label: {
                    Label("\(post["reposts"] as? Int ?? 0)", systemImage: "arrow.2.squarepath")
                        .foregroundStyle(reposted ? neonBlue : .white.opacity(0.8))
                        .frame(maxWidth: .infinity, minHeight: 40)
                }
            }
            .font(.system(size: 13, weight: .medium))
            .buttonStyle(.plain)
            .background(panel.opacity(0.8))
            .clipShape(RoundedRectangle(cornerRadius: 13))
        }
        .padding(15)
        .background(background)
    }

    private func commentsSheet(post: [String: Any]) -> some View {
        VStack(spacing: 12) {
            Text("Şərhlər")
                .font(.title2.bold())
                .padding(.top, 18)

            if comments.isEmpty {
                Text("Hələ şərh yoxdur")
                    .foregroundStyle(.white.opacity(0.55))
            }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(Array(comments.enumerated()), id: \.offset) { _, comment in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(comment["name"] as? String ?? comment["username"] as? String ?? "İstifadəçi")
                                .font(.caption.bold())
                                .foregroundStyle(neonBlue)
                            Text(comment["content"] as? String ?? "")
                                .font(.body)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                }
                .padding(.horizontal, 15)
            }

            HStack {
                TextField("Şərh yaz…", text: $commentText, axis: .vertical)
                    .lineLimit(1...3)
                    .padding(12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                Button {
                    Task { await submitComment(id: post["id"] as? Int ?? 0) }
                } label: {
                    Image(systemName: "paperplane.fill")
                        .foregroundStyle(.white)
                        .padding(13)
                        .background(neonBlue)
                        .clipShape(Circle())
                }
            }
            .padding(15)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(background.ignoresSafeArea())
    }

    @MainActor
    private func loadPosts() async {
        guard !chatLoading else { return }
        chatLoading = true
        defer { chatLoading = false }
        do {
            posts = try await R2TAPI.posts()
            chatError = ""
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func publishPost() async {
        let value = postText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        guard value.count <= 2000 else {
            chatError = "Post maksimum 2000 simvol ola bilər."
            return
        }
        postBusy = true
        defer { postBusy = false }
        do {
            try await R2TAPI.createPost(value)
            postText = ""
            await loadPosts()
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func toggleLike(id: Int, index: Int) async {
        do {
            let result = try await R2TAPI.togglePostLike(id)
            guard posts.indices.contains(index) else { return }
            posts[index]["liked"] = result["liked"] as? Bool ?? false
            posts[index]["likes"] = result["likes"] as? Int ?? 0
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func toggleRepost(id: Int, index: Int) async {
        do {
            let result = try await R2TAPI.togglePostRepost(id)
            guard posts.indices.contains(index) else { return }
            posts[index]["reposted"] = result["reposted"] as? Bool ?? false
            posts[index]["reposts"] = result["reposts"] as? Int ?? 0
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func loadComments(id: Int) async {
        do {
            comments = try await R2TAPI.postComments(id)
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func submitComment(id: Int) async {
        let value = commentText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty else { return }
        do {
            try await R2TAPI.addPostComment(id, content: value)
            commentText = ""
            await loadComments(id: id)
            await loadPosts()
        } catch {
            chatError = error.localizedDescription
        }
    }

    private var publicChatView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 11) {
                Image("R2TLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 40, height: 40)
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                VStack(alignment: .leading, spacing: 3) {
                    Text("R2T")
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(neonBlue)
                    HStack(spacing: 5) {
                        Circle().fill(.green).frame(width: 7, height: 7)
                        Text("Ümumi söhbət")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }

                Spacer()

                Button {
                    selectedTab = 2
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 27))
                        .foregroundStyle(neonBlue)
                }
                .accessibilityLabel("Profil")
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 12)

            Rectangle()
                .fill(neonBlue.opacity(0.22))
                .frame(height: 1)

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Hamı ilə danış 💙")
                        .font(.system(size: 19, weight: .bold))
                    Text("R2T icmasının ümumi söhbəti")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                Button {
                    Task { await loadMessages() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(neonBlue)
                        .padding(10)
                        .background(panel)
                        .clipShape(Circle())
                }
                .accessibilityLabel("Mesajları yenilə")
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 13)

            if !chatError.isEmpty {
                Text(chatError)
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 5)
            }

            if chatLoading && messages.isEmpty {
                Spacer()
                ProgressView("Mesajlar yüklənir…")
                    .tint(neonBlue)
                Spacer()
            } else if messages.isEmpty {
                Spacer()
                Image(systemName: "bubble.left.and.bubble.right")
                    .font(.system(size: 43))
                    .foregroundStyle(neonBlue.opacity(0.8))
                Text("Hələ mesaj yoxdur")
                    .font(.headline)
                    .padding(.top, 8)
                Text("İlk mesajı sən göndər!")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.top, 2)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(messages.enumerated()), id: \.offset) { index, item in
                                messageRow(item)
                                    .id(index)
                            }
                        }
                        .padding(.horizontal, 13)
                        .padding(.vertical, 12)
                    }
                    .refreshable {
                        await loadMessages()
                    }
                    .onChange(of: messages.count) { _ in
                        if !messages.isEmpty {
                            withAnimation {
                                proxy.scrollTo(messages.count - 1, anchor: .bottom)
                            }
                        }
                    }
                }
            }

            HStack(alignment: .bottom, spacing: 10) {
                TextField("Mesajını yaz…", text: $messageText, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                    .overlay {
                        RoundedRectangle(cornerRadius: 22)
                            .stroke(.white.opacity(0.08), lineWidth: 1)
                    }
                    .disabled(sending)

                Button {
                    Task { await sendMessage() }
                } label: {
                    Group {
                        if sending {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 17, weight: .bold))
                        }
                    }
                    .frame(width: 47, height: 47)
                    .foregroundStyle(.white)
                    .background(neonBlue)
                    .clipShape(Circle())
                }
                .disabled(sending || messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .accessibilityLabel("Mesaj göndər")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(background)
        }
        .task {
            if messages.isEmpty {
                await loadMessages()
            }
        }
    }

    private func messageRow(_ item: [String: Any]) -> some View {
        let username = item["username"] as? String ?? "istifadəçi"
        let name = item["name"] as? String ?? username
        let message = item["message"] as? String ?? ""
        let verified = item["verified"] as? Bool ?? false
        let created = item["created_at"] as? String ?? ""

        return HStack(alignment: .top, spacing: 10) {
            ZStack {
                Circle()
                    .fill(neonBlue.opacity(0.18))
                    .frame(width: 39, height: 39)
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(neonBlue)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Text(name)
                        .font(.system(size: 14, weight: .bold))
                        .lineLimit(1)
                    if verified {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(neonBlue)
                    }
                    Text("@\(username)")
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.45))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                Text(message)
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.93))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if !created.isEmpty {
                    Text(created)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.38))
                }
            }
            .padding(11)
            .background(panel)
            .clipShape(RoundedRectangle(cornerRadius: 16))

            Spacer(minLength: 0)
        }
    }

    private var messagesPlaceholder: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "bubble.left.and.bubble.right.fill")
                .font(.system(size: 46))
                .foregroundStyle(neonBlue)
            Text("Söhbətlər")
                .font(.title2.bold())
            Text("Şəxsi söhbətlər növbəti mərhələdə qoşulacaq.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.6))
                .multilineTextAlignment(.center)
            Button("Ümumi söhbətə keç") {
                selectedTab = 0
            }
            .buttonStyle(.borderedProminent)
            .tint(.blue)
            Spacer()
        }
        .padding(25)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var profileView: some View {
        ScrollView {
            VStack(spacing: 17) {
                HStack {
                    Text("Profil")
                        .font(.system(size: 27, weight: .bold))
                    Spacer()
                    Button {
                        logout()
                    } label: {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 19))
                            .foregroundStyle(.red)
                            .padding(11)
                            .background(panel)
                            .clipShape(Circle())
                    }
                    .accessibilityLabel("Hesabdan çıx")
                }

                ZStack {
                    Circle()
                        .fill(neonBlue.opacity(0.15))
                        .frame(width: 100, height: 100)
                    Image(systemName: "person.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(neonBlue)
                }
                .padding(.top, 16)

                Text(currentUser["name"] as? String
                     ?? currentUser["username"] as? String
                     ?? "R2T istifadəçisi")
                    .font(.title2.bold())

                if let username = currentUser["username"] as? String {
                    Text("@\(username)")
                        .foregroundStyle(neonBlue)
                }

                VStack(spacing: 0) {
                    profileInfo("E-poçt", value: currentUser["email"] as? String ?? "—")
                    Divider().overlay(.white.opacity(0.08))
                    profileInfo("İstifadəçi adı", value: currentUser["username"] as? String ?? "—")
                    Divider().overlay(.white.opacity(0.08))
                    profileInfo("Hesab", value: "R2T")
                }
                .padding(15)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 18))

                Text("Profil redaktəsi növbəti mərhələdə əlavə ediləcək.")
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.55))
            }
            .padding(20)
        }
    }

    private func profileInfo(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(.white.opacity(0.6))
            Spacer()
            Text(value)
                .lineLimit(1)
        }
        .font(.system(size: 14))
        .padding(.vertical, 12)
    }

    private func tabButton(_ symbol: String, title: String, tab: Int) -> some View {
        Button {
            selectedTab = tab
        } label: {
            VStack(spacing: 5) {
                Image(systemName: symbol)
                    .font(.system(size: 20))
                Text(title)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(selectedTab == tab ? neonBlue : .white.opacity(0.48))
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white.opacity(0.8))
    }

    @MainActor
    private func login() async {
        let cleanEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanEmail.isEmpty, !password.isEmpty else {
            statusMessage = "E-poçt və şifrəni daxil et."
            return
        }

        isLoading = true
        statusMessage = ""
        defer { isLoading = false }

        do {
            let result = try await R2TAPI.login(email: cleanEmail, password: password)
            guard let token = result["token"] as? String, !token.isEmpty else {
                statusMessage = result["error"] as? String
                    ?? "Giriş tamamlanmadı. Hesab məlumatlarını yoxla."
                return
            }
            currentUser = try await R2TAPI.currentUser()
            isLoggedIn = true
            selectedTab = 0
            await loadMessages()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func restoreSession() async {
        do {
            currentUser = try await R2TAPI.currentUser()
            isLoggedIn = true
            await loadMessages()
        } catch {
            R2TAPI.deleteToken()
        }
    }

    @MainActor
    private func loadMessages() async {
        guard !chatLoading else { return }
        chatLoading = true
        defer { chatLoading = false }

        do {
            messages = try await R2TAPI.publicMessages()
            chatError = ""
        } catch {
            chatError = error.localizedDescription
        }
    }

    @MainActor
    private func sendMessage() async {
        let text = messageText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !sending else { return }
        guard text.count <= 2000 else {
            chatError = "Mesaj maksimum 2000 simvol ola bilər."
            return
        }

        sending = true
        defer { sending = false }

        do {
            try await R2TAPI.sendPublicMessage(text)
            messageText = ""
            await loadMessages()
        } catch {
            chatError = error.localizedDescription
        }
    }

    private func logout() {
        R2TAPI.deleteToken()
        currentUser = [:]
        messages = []
        password = ""
        isLoggedIn = false
        selectedTab = 0
        statusMessage = ""
        chatError = ""
    }
}

private extension View {
    func loginField(_ neonBlue: Color) -> some View {
        self
            .padding(16)
            .background(.white.opacity(0.07))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay {
                RoundedRectangle(cornerRadius: 14)
                    .stroke(neonBlue.opacity(0.45), lineWidth: 1)
            }
    }
}

#Preview {
    ContentView()
}
