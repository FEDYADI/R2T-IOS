import SwiftUI
import UIKit
import PhotosUI
import ImageIO
import UniformTypeIdentifiers
import GoogleSignIn


private struct RemoteProfileImage: UIViewRepresentable {
    let url: URL

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.backgroundColor = .clear
        view.image = UIImage(systemName: "person.fill")
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        context.coordinator.load(url, into: view)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        private var loadedURL: URL?
        private var task: URLSessionDataTask?

        func load(_ url: URL, into view: UIImageView) {
            guard loadedURL != url else { return }
            loadedURL = url
            task?.cancel()

            task = URLSession.shared.dataTask(with: url) { data, _, _ in
                guard let data,
                      let source = CGImageSourceCreateWithData(data as CFData, nil)
                else { return }

                let count = CGImageSourceGetCount(source)
                var frames: [UIImage] = []
                var duration = 0.0

                for i in 0..<min(count, 60) {
                    guard let cg = CGImageSourceCreateImageAtIndex(source, i, nil) else { continue }
                    let props = CGImageSourceCopyPropertiesAtIndex(source, i, nil) as? [CFString: Any]
                    let gif = props?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
                    let delay = (gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double)
                        ?? (gif?[kCGImagePropertyGIFDelayTime] as? Double)
                        ?? 0.1
                    frames.append(UIImage(cgImage: cg))
                    duration += max(delay, 0.02)
                }

                let image: UIImage?
                if count > 1, !frames.isEmpty {
                    image = UIImage.animatedImage(with: frames, duration: duration)
                } else {
                    image = UIImage(data: data)
                }

                DispatchQueue.main.async {
                    guard self.loadedURL == url else { return }
                    if let image, let frames = image.images, !frames.isEmpty {
                        view.stopAnimating()
                        view.image = nil
                        view.animationImages = frames
                        view.animationDuration = image.duration
                        view.animationRepeatCount = 0
                        view.startAnimating()
                    } else {
                        view.stopAnimating()
                        view.animationImages = nil
                        view.image = image
                    }
                }
            }
            task?.resume()
        }
    }
}

struct ContentView: View {
    @StateObject private var localization = R2TLocalization.shared
    @State private var email = ""
    @State private var password = ""

    @State private var showRegisterSheet = false
    @State private var showVerifySheet = false
    @State private var registerName = ""
    @State private var registerUsername = ""
    @State private var registerEmail = ""
    @State private var registerPassword = ""
    @State private var verificationEmail = ""
    @State private var verificationCode = ""
    @State private var registrationBusy = false
    @State private var verificationBusy = false
    @State private var registrationStatus = ""
    @State private var verificationStatus = ""

    @State private var showPassword = false
    @State private var isLoading = false
    @State private var statusMessage = ""
    @State private var isLoggedIn = false
    @State private var sessionChecked = false
    @State private var currentUser: [String: Any] = [:]

    @State private var selectedTab = 0
    @State private var directChatUserID = 0
    @State private var showSideMenu = false
    @State private var showReels = false
    @State private var groups: [[String: Any]] = []
    @State private var groupsLoading = false
    @State private var groupsError = ""
    @State private var showCreateGroup = false
    @State private var showJoinGroup = false
    @State private var newGroupName = ""
    @State private var newGroupDescription = ""
    @State private var inviteCode = ""
    @State private var groupActionError = ""
    @State private var groupActionBusy = false
    @State private var activeGroup: [String: Any]?
    @State private var activeGroupMessages: [[String: Any]] = []
    @State private var activeGroupMembers: [[String: Any]] = []
    @State private var groupChatText = ""
    @State private var groupChatLoading = false
    @State private var groupChatSending = false
    @State private var groupChatError = ""
    @State private var showGroupChat = false

    @State private var showGroupProfile = false

    @State private var pendingGroupMemberId: Int?
    @State private var pendingGroupMemberName = ""
    @State private var showRemoveGroupMemberConfirmation = false
    @State private var showLeaveGroupConfirmation = false
    @State private var showDeleteGroupConfirmation = false
    @State private var groupDestructiveActionBusy = false
    @State private var groupDestructiveActionError = ""

    @State private var showGroupSettings = false
    @State private var selectedGroupAvatarItem: PhotosPickerItem?
    @State private var groupSettingsName = ""
    @State private var groupSettingsMessagesEnabled = true
    @State private var groupSettingsCallPermission = "everyone"
    @State private var groupSettingsBusy = false
    @State private var groupSettingsError = ""
    @State private var groupAvatarBusy = false
    @State private var groupProfileError = ""
    @State private var messages: [[String: Any]] = []
    @State private var posts: [[String: Any]] = []
    @State private var myProfilePosts: [[String: Any]] = []
    @State private var myProfileReposts: [[String: Any]] = []
    @State private var myProfilePostsLoading = false
    @State private var myProfilePostsError = ""
    @State private var myProfileSection = 0
    @State private var postText = ""
    @State private var postBusy = false
    @State private var commentPost: [String: Any]? = nil
    @State private var comments: [[String: Any]] = []
    @State private var commentText = ""
    @State private var messageText = ""
    @State private var chatLoading = false
    @State private var postsLoading = false
    @State private var sending = false
    @State private var chatError = ""

    @State private var showSettings = false
    @State private var settingsDarkMode = true
    @State private var settingsSounds = true
    @State private var settingsPrivacyEnabled = true
    @State private var settingsPrivacyLoading = false
    @State private var settingsPrivacySaving = false
    @State private var settingsPrivacyError = ""
    @State private var settingsEmailNotificationsEnabled = false
    @State private var settingsEmailNotificationsLoading = false
    @State private var settingsEmailNotificationsSaving = false
    @State private var settingsEmailNotificationsError = ""

    @State private var showEditProfile = false
    @State private var editName = ""
    @State private var editUsername = ""
    @State private var editBio = ""
    @State private var selectedAvatarItem: PhotosPickerItem?
    @State private var selectedCoverItem: PhotosPickerItem?
    @State private var profileSaving = false
    @State private var followerTotal = 0
    @State private var followingTotal = 0
    @State private var otherProfile: [String: Any] = [:]
    @State private var otherProfilePosts: [[String: Any]] = []
    @State private var otherProfileReposts: [[String: Any]] = []
    @State private var otherProfileLoading = false
    @State private var otherProfileError = ""
    @State private var otherProfileFollowing = false
    @State private var otherProfileBusy = false
    @State private var showOtherProfile = false
    @State private var otherProfileID = 0


    private let background = Color(red: 7/255, green: 12/255, blue: 30/255)
    private let panel = Color(red: 15/255, green: 23/255, blue: 43/255)
    private let neonBlue = Color(red: 70/255, green: 170/255, blue: 255/255)

    var body: some View {
        ZStack {
            background.ignoresSafeArea()
            if isLoggedIn {
                appView
            } else if sessionChecked {
                loginView
            } else {
                ProgressView()
                    .tint(neonBlue)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(.dark)
        .fullScreenCover(isPresented: $showReels) {
            ReelsView()
        }
        .sheet(isPresented: $showOtherProfile) {
            otherProfileView
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showSettings) {
            settingsView
        }
        .fullScreenCover(isPresented: $showGroupChat) {
            groupChatView
                .preferredColorScheme(.dark)
                .ignoresSafeArea(.container, edges: .all)
        }
        .sheet(isPresented: $showRegisterSheet) {
            registrationView
                .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showVerifySheet) {
            verificationView
                .preferredColorScheme(.dark)
        }
        .task {
            if R2TAPI.loadToken() != nil {
                await restoreSession()
            }
            sessionChecked = true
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

                    Text(localization.text("tagline"))
                        .font(.system(size: 16))
                        .foregroundStyle(.white.opacity(0.7))

                    Text(localization.text("connect_with_everyone"))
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

                Text(localization.text("welcome"))
                    .font(.system(size: 28, weight: .bold))

                Text(localization.text("login_subtitle"))
                    .foregroundStyle(.white.opacity(0.65))

                VStack(alignment: .leading, spacing: 9) {
                    fieldLabel(localization.text("email").uppercased())
                    TextField(localization.text("email_placeholder"), text: $email)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .loginField(neonBlue)

                    fieldLabel(localization.text("password").uppercased())
                        .padding(.top, 8)

                    Group {
                        if showPassword {
                            TextField(localization.text("password_placeholder"), text: $password)
                        } else {
                            SecureField(localization.text("password_placeholder"), text: $password)
                        }
                    }
                    .textContentType(.password)
                    .textInputAutocapitalization(.never)
                    .loginField(neonBlue)

                    Toggle(localization.text("show_password"), isOn: $showPassword)
                        .tint(neonBlue)
                }

                Button {
                    Task { await login() }
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView().tint(.white)
                        } else {
                            Text(localization.text("login").uppercased())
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

                                Button {
                    startGoogleSignIn()
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "g.circle.fill")
                            .font(.system(size: 22))
                        Text(localization.text("google_continue"))
                            .fontWeight(.semibold)
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(panel)
                    .clipShape(RoundedRectangle(cornerRadius: 15))
                    .overlay {
                        RoundedRectangle(cornerRadius: 15)
                            .stroke(neonBlue.opacity(0.65), lineWidth: 1)
                    }
                }
                .disabled(isLoading)

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }

                Button {
                    registerName = ""
                    registerUsername = ""
                    registerEmail = email
                    registerPassword = ""
                    registrationStatus = ""
                    showRegisterSheet = true
                } label: {
                    HStack(spacing: 6) {
                        Text(localization.text("no_account"))
                            .foregroundStyle(.white.opacity(0.7))
                        Text(localization.text("create_account"))
                            .fontWeight(.bold)
                            .foregroundStyle(neonBlue)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .disabled(isLoading)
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
            } else if selectedTab == 2 {
                groupsView
            } else {
                profileView
            }

            HStack(spacing: 0) {
                tabButton("house.fill", title: localization.text("home"), tab: 0)
                tabButton("bubble.left.and.bubble.right.fill", title: localization.text("chats"), tab: 1)
                tabButton("person.3.fill", title: localization.text("groups"), tab: 2)
                tabButton("person.crop.circle.fill", title: localization.text("profile"), tab: 3)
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
        .overlay {
            if showSideMenu {
                ZStack(alignment: .leading) {
                    Color.black.opacity(0.55)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                showSideMenu = false
                            }
                        }

                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 12) {
                            Image("R2TLogo")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 54, height: 54)
                                .clipShape(RoundedRectangle(cornerRadius: 15))
                            VStack(alignment: .leading, spacing: 4) {
                                Text("R2T")
                                    .font(.system(size: 25, weight: .bold))
                                    .foregroundStyle(neonBlue)
                                Text("@\(currentUser["username"] as? String ?? "user")")
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.65))
                            }
                        }
                        .padding(20)

                        Rectangle()
                            .fill(.white.opacity(0.1))
                            .frame(height: 1)

                        sideMenuItem("house.fill", title: localization.text("menu_home"), tab: 0)
                        sideMenuItem("bubble.left.and.bubble.right.fill", title: localization.text("menu_chats"), tab: 1)
                        sideMenuItem("person.3.fill", title: localization.text("menu_groups"), tab: 2)
                        sideMenuItem("person.crop.circle.fill", title: localization.text("menu_profile"), tab: 3)

                        Button {
                            showSideMenu = false
                            showReels = true
                        } label: {
                            Label("Reels", systemImage: "play.rectangle.fill")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(18)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        Button {
                            withAnimation(.easeInOut(duration: 0.25)) {
                                showSideMenu = false
                            }
                            logout()
                        } label: {
                            Label(localization.text("logout"), systemImage: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.red)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(18)
                        }
                    }
                    .frame(width: 290)
                    .frame(maxHeight: .infinity)
                    .background(panel)
                    .transition(.move(edge: .leading))
                }
                .zIndex(10)
            }
        }
    }

    private func sideMenuItem(_ symbol: String, title: String, tab: Int) -> some View {
        Button {
            selectedTab = tab
            withAnimation(.easeInOut(duration: 0.25)) {
                showSideMenu = false
            }
        } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(selectedTab == tab ? neonBlue : .white)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(18)
                .background(selectedTab == tab ? neonBlue.opacity(0.12) : .clear)
        }
        .buttonStyle(.plain)
    }

    private var postFeedView: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        showSideMenu = true
                    }
                } label: {
                    HStack(spacing: 10) {
                        Image("R2TLogo")
                            .resizable().scaledToFit()
                            .frame(width: 40, height: 40)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        VStack(alignment: .leading, spacing: 3) {
                            Text("R2T")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(neonBlue)
                            Text(localization.text("tagline"))
                                .font(.caption)
                                .foregroundStyle(.white.opacity(0.6))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Button {
                    showReels = true
                } label: {
                    Image(systemName: "play.rectangle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(neonBlue)
                        .padding(11)
                        .background(panel)
                        .clipShape(Circle())
                }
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
                    selectedTab = 3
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
                profileImageURL(currentUser["avatar"] as? String)
                    .frame(width: 39, height: 39)
                    .clipShape(Circle())

                TextField(localization.text("post_placeholder"), text: $postText, axis: .vertical)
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
                if postsLoading {
                    ProgressView(localization.text("loading_posts")).tint(neonBlue)
                } else {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 40))
                        .foregroundStyle(neonBlue)
                    Text(localization.text("no_posts"))
                        .font(.headline)
                        .padding(.top, 8)
                    Text(localization.text("first_post"))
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
                Button {
                    let authorID = (post["user_id"] as? Int)
                        ?? (post["user_id"] as? NSNumber)?.intValue
                        ?? (post["author_id"] as? Int)
                        ?? (post["author_id"] as? NSNumber)?.intValue
                        ?? 0
                    if authorID > 0 {
                        openOtherProfile(authorID)
                    } else {
                        otherProfileError = "Müəllif ID-si paylaşım məlumatında tapılmadı."
                    }
                } label: {
                    HStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(neonBlue.opacity(0.18))
                                .frame(width: 43, height: 43)

                            if let avatar = post["avatar"] as? String,
                               !avatar.isEmpty {
                                profileImageURL(avatar)
                                    .frame(width: 43, height: 43)
                                    .clipShape(Circle())
                            } else {
                                Text(String(name.prefix(1)).uppercased())
                                    .font(.headline)
                                    .foregroundStyle(neonBlue)
                            }
                        }

                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 4) {
                                Text(name)
                                    .font(.system(size: 14, weight: .bold))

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
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Spacer()
                Menu {
                    ShareLink(item: "https://share.r2t.lat/p/\(id)") {
                        Label(localization.text("share"), systemImage: "square.and.arrow.up")
                    }
                    Button {
                        UIPasteboard.general.string = "https://share.r2t.lat/p/\(id)"
                    } label: {
                        Label(localization.text("copy_link"), systemImage: "link")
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
            Text(localization.text("comments"))
                .font(.title2.bold())
                .padding(.top, 18)

            if comments.isEmpty {
                Text(localization.text("no_comments"))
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
                TextField(localization.text("write_comment"), text: $commentText, axis: .vertical)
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
        guard !postsLoading else { return }
        postsLoading = true
        defer { postsLoading = false }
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
                        Text(localization.text("public_chat"))
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.65))
                    }
                }

                Spacer()

                Button {
                    selectedTab = 3
                } label: {
                    Image(systemName: "person.crop.circle")
                        .font(.system(size: 27))
                        .foregroundStyle(neonBlue)
                }
                .accessibilityLabel(localization.text("profile"))
            }
            .padding(.horizontal, 17)
            .padding(.vertical, 12)

            Rectangle()
                .fill(neonBlue.opacity(0.22))
                .frame(height: 1)

            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(localization.text("talk_everyone"))
                        .font(.system(size: 19, weight: .bold))
                    Text(localization.text("community_chat"))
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
                .accessibilityLabel(localization.text("refresh_messages"))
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
                Text(localization.text("no_messages"))
                    .font(.headline)
                    .padding(.top, 8)
                Text(localization.text("first_message"))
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
                TextField(localization.text("write_message"), text: $messageText, axis: .vertical)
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
                .accessibilityLabel(localization.text("send_message"))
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
        let avatar = item["avatar"] as? String
        let senderID = (item["sender_id"] as? Int)
            ?? (item["sender_id"] as? NSNumber)?.intValue
            ?? (item["user_id"] as? Int)
            ?? (item["user_id"] as? NSNumber)?.intValue
            ?? 0

        return HStack(alignment: .top, spacing: 10) {
            Button {
                openOtherProfile(senderID)
            } label: {
                Group {
                    if let avatar, !avatar.isEmpty {
                        profileImageURL(avatar)
                            .frame(width: 42, height: 42)
                            .clipShape(Circle())
                    } else {
                        ZStack {
                            Circle()
                                .fill(neonBlue.opacity(0.18))
                            Text(String(name.prefix(1)).uppercased())
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(neonBlue)
                        }
                        .frame(width: 42, height: 42)
                    }
                }
                .overlay(Circle().stroke(neonBlue.opacity(0.35), lineWidth: 1))
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(senderID <= 0)
            .accessibilityLabel(localization.text("open_user_profile").replacingOccurrences(of: "%@", with: name))

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Button {
                        openOtherProfile(senderID)
                    } label: {
                        Text(name)
                            .font(.system(size: 14, weight: .bold))
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                    .disabled(senderID <= 0)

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

    private var groupsView: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(localization.text("groups"))
                        .font(.system(size: 27, weight: .bold))
                        .foregroundStyle(.white)
                    Text(localization.text("chat_together"))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                }
                Spacer()
                Button {
                    Task { await loadGroups() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(neonBlue)
                        .padding(11)
                        .background(panel)
                        .clipShape(Circle())
                }
                Button {
                    groupActionError = ""
                    newGroupName = ""
                    newGroupDescription = ""
                    showCreateGroup = true
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(11)
                        .background(neonBlue)
                        .clipShape(Circle())
                }
            }
            .padding(16)

            HStack(spacing: 10) {
                Button {
                    groupActionError = ""
                    inviteCode = ""
                    showJoinGroup = true
                } label: {
                    Label(localization.text("join_with_invite"), systemImage: "link")
                        .font(.system(size: 13, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 13))
                }
            }
            .padding(.horizontal, 16)

            if !groupsError.isEmpty {
                Text(groupsError)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .padding(12)
            }

            if groupsLoading && groups.isEmpty {
                Spacer()
                ProgressView(localization.text("loading_groups"))
                    .tint(neonBlue)
                Spacer()
            } else if groups.isEmpty {
                Spacer()
                Image(systemName: "person.3.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(neonBlue)
                    .padding(.bottom, 8)
                Text(localization.text("no_groups"))
                    .font(.system(size: 20, weight: .bold))
                Text(localization.text("create_or_join_group"))
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.6))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 28)
                Button(localization.text("create_first_group")) {
                    newGroupName = ""
                    newGroupDescription = ""
                    showCreateGroup = true
                }
                .fontWeight(.bold)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(neonBlue)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .padding(.top, 14)
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 10) {
                        ForEach(Array(groups.enumerated()), id: \.offset) { _, group in
                            HStack(spacing: 12) {
                                Group {
                                    let avatar = (group["avatar"] as? String)
                                        ?? (group["avatar_url"] as? String)

                                    if let avatar, !avatar.isEmpty {
                                        profileImageURL(avatar)
                                    } else {
                                        ZStack {
                                            Circle().fill(neonBlue.opacity(0.16))
                                            Image(systemName: "person.3.fill")
                                                .font(.system(size: 21))
                                                .foregroundStyle(neonBlue)
                                        }
                                    }
                                }
                                .frame(width: 54, height: 54)
                                .clipShape(Circle())

                                VStack(alignment: .leading, spacing: 5) {
                                    Text(group["name"] as? String ?? "Adsız qrup")
                                        .font(.system(size: 16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text("\(group["member_count"] as? Int ?? 1) " + localization.text("members"))
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.6))
                                    let preview = (group["last_message_text"] as? String ?? "")
                                    Text(preview.isEmpty ? "Hələ mesaj yoxdur" : preview)
                                        .font(.system(size: 13))
                                        .foregroundStyle(.white.opacity(0.65))
                                        .lineLimit(2)
                                }
                                Spacer(minLength: 4)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(neonBlue)
                            }
                            .padding(12)
                            .background(panel)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                            .contentShape(Rectangle())
                            .onTapGesture {
                                Task {
                                    await openGroupChat(group)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            }
        }
        .task {
            if groups.isEmpty {
                await loadGroups()
            }
        }
        .sheet(isPresented: $showCreateGroup) {
            NavigationView {
                Form {
                    Section(localization.text("group_settings")) {
                        TextField(localization.text("group_name"), text: $newGroupName)
                            .textInputAutocapitalization(.sentences)
                        TextField(localization.text("group_description"), text: $newGroupDescription, axis: .vertical)
                            .lineLimit(2...4)
                    }
                    if !groupActionError.isEmpty {
                        Text(groupActionError).foregroundStyle(.red)
                    }
                    Section {
                        Button {
                            Task { await createGroupNow() }
                        } label: {
                            HStack {
                                Spacer()
                                if groupActionBusy {
                                    ProgressView()
                                } else {
                                    Text(localization.text("create_group")).fontWeight(.bold)
                                }
                                Spacer()
                            }
                        }
                        .disabled(groupActionBusy || newGroupName.trimmingCharacters(in: .whitespacesAndNewlines).count < 2)
                    }
                }
                .navigationTitle(localization.text("new_group"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localization.text("close")) { showCreateGroup = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
        .sheet(isPresented: $showJoinGroup) {
            NavigationView {
                Form {
                    Section(localization.text("invite_code")) {
                        TextField(localization.text("enter_invite_code"), text: $inviteCode)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    if !groupActionError.isEmpty {
                        Text(groupActionError).foregroundStyle(.red)
                    }
                    Section {
                        Button {
                            Task { await joinGroupNow() }
                        } label: {
                            HStack {
                                Spacer()
                                if groupActionBusy {
                                    ProgressView()
                                } else {
                                    Text(localization.text("join_group")).fontWeight(.bold)
                                }
                                Spacer()
                            }
                        }
                        .disabled(groupActionBusy || inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .navigationTitle(localization.text("join_group"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localization.text("close")) { showJoinGroup = false }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }


    @MainActor
    private func openGroupChat(_ group: [String: Any]) async {
        guard let id = group["id"] as? Int else {
            groupActionError = "Qrup ID-si tapılmadı."
            return
        }

        // Çatı dərhal göstər, məlumatları arxa planda yüklə.
        activeGroup = group
        activeGroupMessages = []
        activeGroupMembers = []
        groupChatError = ""
        groupChatLoading = true
        showGroupChat = true

        defer { groupChatLoading = false }

        do {
            async let infoRequest = R2TAPI.groupInfo(id)
            async let messagesRequest = R2TAPI.groupMessages(id)

            let info = try await infoRequest
            let messages = try await messagesRequest

            activeGroup = info["group"] as? [String: Any] ?? group
            activeGroupMembers = info["members"] as? [[String: Any]] ?? []
            activeGroupMessages = messages
            checkGroupNotifications(messages)
        } catch {
            groupChatError = error.localizedDescription
        }
    }

    @MainActor
    private func reloadGroupChat() async {
        guard let id = activeGroup?["id"] as? Int else { return }

        do {
            let info = try await R2TAPI.groupInfo(id)
            activeGroup = info["group"] as? [String: Any] ?? activeGroup
            activeGroupMembers = info["members"] as? [[String: Any]] ?? []
            let freshMessages = try await R2TAPI.groupMessages(id)
            activeGroupMessages = freshMessages
            checkGroupNotifications(freshMessages)
            groupChatError = ""
        } catch {
            groupChatError = error.localizedDescription
        }
    }

    @MainActor
    private func checkGroupNotifications(_ messages: [[String: Any]]) {
        let myID = (currentUser["id"] as? Int)
            ?? (currentUser["id"] as? NSNumber)?.intValue
            ?? -1

        let groupID = (activeGroup?["id"] as? Int)
            ?? (activeGroup?["id"] as? NSNumber)?.intValue
            ?? 0

        guard myID > 0, groupID > 0 else { return }

        let groupName = activeGroup?["name"] as? String ?? "Qrup"

        R2TNotificationManager.shared.observeMessages(
            messages,
            conversationID: "group-\(groupID)",
            currentUserID: myID,
            title: groupName
        )
    }

    @MainActor
    private func sendGroupChatMessage() async {
        guard let id = activeGroup?["id"] as? Int else { return }

        let text = groupChatText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !groupChatSending else { return }

        groupChatSending = true
        groupChatError = ""

        do {
            try await R2TAPI.sendGroupMessage(id, message: text)
            groupChatText = ""
            await reloadGroupChat()
        } catch {
            groupChatError = error.localizedDescription
        }

        groupChatSending = false
    }

    private var groupChatView: some View {
        NavigationView {
            VStack(spacing: 0) {
                if !activeGroupMembers.isEmpty {
                    DisclosureGroup(localization.text("members") + " (\(activeGroupMembers.count))") {
                        ForEach(Array(activeGroupMembers.enumerated()), id: \.offset) { _, member in
                            HStack(spacing: 10) {
                                Image(systemName: "person.crop.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(neonBlue)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(member["name"] as? String
                                         ?? member["username"] as? String
                                         ?? "İstifadəçi")
                                    if let role = member["role"] as? String {
                                        Text(role == "owner" ? localization.text("group_owner") :
                                             role == "admin" ? "Admin" : localization.text("group_member"))
                                            .font(.caption)
                                            .foregroundStyle(.white.opacity(0.6))
                                    }
                                }
                                Spacer()
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .padding()
                }

                if groupChatLoading {
                    ProgressView("Yüklənir...")
                        .padding()
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(activeGroupMessages.enumerated()), id: \.offset) { index, message in
    let senderName = message["name"] as? String
        ?? message["username"] as? String
        ?? "İstifadəçi"
    let senderAvatar = message["avatar"] as? String
    let senderID = (message["sender_id"] as? Int)
        ?? (message["sender_id"] as? NSNumber)?.intValue
        ?? (message["user_id"] as? Int)
        ?? (message["user_id"] as? NSNumber)?.intValue
        ?? 0

    HStack(alignment: .top, spacing: 10) {
        Button {
            openOtherProfile(senderID)
        } label: {
            Group {
                if let senderAvatar, !senderAvatar.isEmpty {
                    profileImageURL(senderAvatar)
                        .frame(width: 42, height: 42)
                        .clipShape(Circle())
                } else {
                    ZStack {
                        Circle().fill(neonBlue.opacity(0.18))
                        Image(systemName: "person.fill")
                            .foregroundStyle(neonBlue)
                    }
                    .frame(width: 42, height: 42)
                }
            }
            .overlay(Circle().stroke(neonBlue.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .disabled(senderID <= 0)

        VStack(alignment: .leading, spacing: 5) {
            Button {
                openOtherProfile(senderID)
            } label: {
                Text(senderName)
                    .font(.caption.bold())
                    .foregroundStyle(neonBlue)
            }
            .buttonStyle(.plain)
            .disabled(senderID <= 0)

            Text(message["message"] as? String ?? "")
                .foregroundStyle(.white)
                .textSelection(.enabled)

            Text(message["created_at"] as? String ?? "")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.45))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    .padding(12)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(panel)
    .clipShape(RoundedRectangle(cornerRadius: 14))
    .id(index)
}
                            }
                        }
                        .padding()
                    .onChange(of: activeGroupMessages.count) { count in
                        if count > 0 {
                            withAnimation {
                                proxy.scrollTo(count - 1, anchor: .bottom)
                            }
                        }
                    }
                }

                if !groupChatError.isEmpty {
                    Text(groupChatError)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                }

                HStack(spacing: 10) {
                    TextField(localization.text("write_message"), text: $groupChatText, axis: .vertical)
                        .lineLimit(1...4)
                        .padding(12)
                        .background(panel)
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                    Button {
                        Task { await sendGroupChatMessage() }
                    } label: {
                        if groupChatSending {
                            ProgressView()
                        } else {
                            Image(systemName: "paperplane.fill")
                                .font(.system(size: 18, weight: .bold))
                        }
                    }
                    .disabled(groupChatSending ||
                              groupChatText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .padding(12)
                    .background(neonBlue)
                    .foregroundStyle(.white)
                    .clipShape(Circle())
                }
                .padding()
            }
            .background(background.ignoresSafeArea())
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(localization.text("close")) {
                        showGroupChat = false
                    }
                }
                ToolbarItem(placement: .principal) {
                    Button {
                        showGroupProfile = true
                    } label: {
                        HStack(spacing: 8) {
                            Group {
                                if let avatar = activeGroup?["avatar"] as? String,
                                   !avatar.isEmpty {
                                    profileImageURL(avatar)
                                } else {
                                    Image(systemName: "person.3.fill")
                                        .resizable()
                                        .scaledToFit()
                                        .padding(7)
                                        .background(neonBlue.opacity(0.18))
                                }
                            }
                            .frame(width: 34, height: 34)
                            .clipShape(Circle())

                            VStack(alignment: .leading, spacing: 2) {
                                Text(activeGroup?["name"] as? String ?? "Qrup")
                                    .font(.system(size: 14, weight: .bold))
                                    .lineLimit(1)
                                Text("\(activeGroupMembers.count) " + localization.text("members"))
                                    .font(.system(size: 10))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Menu {
                        Button {
                            showGroupProfile = true
                        } label: {
                            Label(localization.text("group_profile"), systemImage: "person.3")
                        }

                        Button {
                            showGroupSettings = true
                        } label: {
                            Label(localization.text("group_settings"), systemImage: "gearshape")
                        }

                        Button {
                            Task { await reloadGroupChat() }
                        } label: {
                            Label(localization.text("refresh"), systemImage: "arrow.clockwise")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 20, weight: .semibold))
                    }
                }
            }
            .sheet(isPresented: $showGroupProfile) {
                groupProfileSheet
            }
            .sheet(isPresented: $showGroupSettings) {
                groupSettingsSheet
            }
            .task {
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    if Task.isCancelled || !showGroupChat { break }
                    await reloadGroupChat()
                }
            }
        }
    }

    @MainActor

    private var groupProfileSheet: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 18) {
                    Group {
                        if let avatar = activeGroup?["avatar"] as? String,
                           !avatar.isEmpty {
                            profileImageURL(avatar)
                        } else {
                            ZStack {
                                Circle().fill(neonBlue.opacity(0.18))
                                Image(systemName: "person.3.fill")
                                    .font(.system(size: 42))
                                    .foregroundStyle(neonBlue)
                            }
                        }
                    }
                    .frame(width: 112, height: 112)
                    .clipShape(Circle())
                    .padding(.top, 22)

                    Text(activeGroup?["name"] as? String ?? "Qrup")
                        .font(.system(size: 23, weight: .bold))
                    Text("\(activeGroupMembers.count) " + localization.text("members"))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if (activeGroup?["role"] as? String) == "owner" {
                        PhotosPicker(
                            selection: $selectedGroupAvatarItem,
                            matching: .images
                        ) {
                            Label(localization.text("cover_select"), systemImage: "camera")
                                .frame(maxWidth: .infinity)
                                .padding(12)
                                .background(neonBlue.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(groupAvatarBusy)
                        .onChange(of: selectedGroupAvatarItem) { item in
                            guard let item else { return }
                            Task {
                                guard let data = try? await item.loadTransferable(type: Data.self) else {
                                    groupProfileError = "Şəkli oxumaq mümkün olmadı."
                                    return
                                }
                                await uploadActiveGroupAvatar(data)
                                selectedGroupAvatarItem = nil
                            }
                        }
                    }

                    if groupAvatarBusy {
                        ProgressView("Şəkil yüklənir…")
                    }

                    if (activeGroup?["role"] as? String) == "owner" {
                        Button {
                            Task { await renewActiveGroupInvite() }
                        } label: {
                            Label(localization.text("refresh_invite_link"), systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(groupAvatarBusy || groupSettingsBusy)
                    }

                    if let link = activeGroup?["invite_link"] as? String,
                       !link.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(localization.text("invite_code"))
                                .font(.headline)
                            Text(link)
                                .font(.footnote)
                                .textSelection(.enabled)
                            Button {
                                UIPasteboard.general.string = link
                                groupProfileError = "Dəvət linki köçürüldü."
                            } label: {
                                Label(localization.text("copy_link"), systemImage: "doc.on.doc")
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(neonBlue)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding()
                        .background(neonBlue.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text(localization.text("members"))
                            .font(.headline)

                        ForEach(Array(activeGroupMembers.enumerated()), id: \.offset) { _, member in
                            HStack(spacing: 10) {
                                if let avatar = member["avatar"] as? String,
                                   !avatar.isEmpty {
                                    profileImageURL(avatar)
                                        .frame(width: 42, height: 42)
                                        .clipShape(Circle())
                                } else {
                                    Image(systemName: "person.crop.circle.fill")
                                        .font(.system(size: 38))
                                        .foregroundStyle(neonBlue)
                                }

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(member["name"] as? String
                                         ?? member["username"] as? String
                                         ?? "İstifadəçi")
                                        .font(.system(size: 15, weight: .semibold))
                                    Text({
                                        switch member["role"] as? String ?? "member" {
                                        case "owner": return localization.text("group_owner")
                                        case "admin": return "Admin"
                                        default: return localization.text("group_member")
                                        }
                                    }())
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                }
                                Spacer()

                                let myRole = activeGroup?["role"] as? String ?? "member"
                                let memberRole = member["role"] as? String ?? "member"
                                let memberId = (member["id"] as? Int)
                                    ?? (member["user_id"] as? Int)
                                let isOwnerMember = memberRole == "owner"

                                if let memberId,
                                   memberId != (activeGroup?["owner_id"] as? Int),
                                   !isOwnerMember {
                                    Menu {
                                        if myRole == "owner" && memberRole != "admin" {
                                            Button {
                                                Task { await promoteActiveGroupMember(memberId) }
                                            } label: {
                                                Label(localization.text("make_admin"), systemImage: "person.badge.key")
                                            }
                                        }

                                        if myRole == "owner" ||
                                           (myRole == "admin" && memberRole == "member") {
                                            Button(role: .destructive) {
                                                pendingGroupMemberId = memberId
                                                pendingGroupMemberName =
                                                    member["name"] as? String
                                                    ?? member["username"] as? String
                                                    ?? localization.text("this_member")
                                                showRemoveGroupMemberConfirmation = true
                                            } label: {
                                                Label(localization.text("remove"), systemImage: "person.crop.circle.badge.minus")
                                            }
                                        }
                                    } label: {
                                        Image(systemName: "ellipsis")
                                            .font(.system(size: 17, weight: .semibold))
                                            .padding(8)
                                    }
                                }
                            }
                            .padding(.vertical, 3)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(neonBlue.opacity(0.06))
                    .clipShape(RoundedRectangle(cornerRadius: 14))


                    Divider()

                    if (activeGroup?["role"] as? String) == "owner" {
                        Button(role: .destructive) {
                            showDeleteGroupConfirmation = true
                        } label: {
                            Label(localization.text("delete_group"), systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(groupDestructiveActionBusy)
                    } else {
                        Button(role: .destructive) {
                            showLeaveGroupConfirmation = true
                        } label: {
                            Label(localization.text("leave_group"), systemImage: "rectangle.portrait.and.arrow.right")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(groupDestructiveActionBusy)
                    }

                    if groupDestructiveActionBusy {
                        ProgressView("Əməliyyat icra olunur…")
                    }

                    if !groupDestructiveActionError.isEmpty {
                        Text(groupDestructiveActionError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                    }

                    if !groupProfileError.isEmpty {
                        Text(groupProfileError)
                            .font(.footnote)
                            .foregroundStyle(neonBlue)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(background.ignoresSafeArea())
            .navigationTitle(localization.text("group_profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(localization.text("close")) { showGroupProfile = false }
                }
            }

            .alert(localization.text("remove_member_title"), isPresented: $showRemoveGroupMemberConfirmation) {
                Button(localization.text("cancel"), role: .cancel) {
                    pendingGroupMemberId = nil
                }
                Button(localization.text("remove"), role: .destructive) {
                    if let id = pendingGroupMemberId {
                        Task { await removeActiveGroupMember(id) }
                    }
                }
            } message: {
                Text(localization.text("remove_member_message").replacingOccurrences(of: "%@", with: pendingGroupMemberName))
            }
        }

        .alert(localization.text("leave_group_title"), isPresented: $showLeaveGroupConfirmation) {
            Button(localization.text("cancel"), role: .cancel) {}
            Button(localization.text("leave_group"), role: .destructive) {
                Task { await leaveActiveGroup() }
            }
        } message: {
            Text(localization.text("leave_group_message"))
        }
        .alert(localization.text("delete_group_title"), isPresented: $showDeleteGroupConfirmation) {
            Button(localization.text("cancel"), role: .cancel) {}
            Button(localization.text("delete_group"), role: .destructive) {
                Task { await deleteActiveGroup() }
            }
        } message: {
            Text(localization.text("delete_group_message"))
        }
        .preferredColorScheme(.dark)
    }

    private var groupSettingsSheet: some View {
        NavigationView {
            Form {
                Section(localization.text("group_settings")) {
                    TextField(localization.text("group_name"), text: $groupSettingsName)
                        .disabled((activeGroup?["role"] as? String) != "owner")

                    Toggle(
                        localization.text("members_can_message"),
                        isOn: $groupSettingsMessagesEnabled
                    )
                    .disabled((activeGroup?["role"] as? String) != "owner")

                    Picker(localization.text("call_permission"), selection: $groupSettingsCallPermission) {
                        Text(localization.text("everyone")).tag("everyone")
                        Text(localization.text("admins_only")).tag("admins")
                        Text(localization.text("disabled")).tag("disabled")
                    }
                    .disabled(
                        !["owner", "admin"].contains(activeGroup?["role"] as? String ?? "member")
                    )
                }

                if !groupSettingsError.isEmpty {
                    Section {
                        Text(groupSettingsError)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await saveActiveGroupSettings() }
                    } label: {
                        HStack {
                            Spacer()
                            if groupSettingsBusy {
                                ProgressView()
                            } else {
                                Text(localization.text("save_settings"))
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(groupSettingsBusy)
                }
            }
            .navigationTitle(localization.text("group_settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(localization.text("cancel")) { showGroupSettings = false }
                }
            }
            .onAppear {
                groupSettingsName = activeGroup?["name"] as? String ?? ""
                if let value = activeGroup?["messages_enabled"] as? Bool {
                    groupSettingsMessagesEnabled = value
                } else {
                    groupSettingsMessagesEnabled =
                        (activeGroup?["messages_enabled"] as? Int ?? 1) != 0
                }
                groupSettingsCallPermission =
                    activeGroup?["call_permission"] as? String ?? "everyone"
                groupSettingsError = ""
            }
        }
        .preferredColorScheme(.dark)
    }

    @MainActor
    private func uploadActiveGroupAvatar(_ data: Data) async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupAvatarBusy = true
        defer { groupAvatarBusy = false }

        do {
            let result = try await R2TAPI.uploadGroupAvatar(id, data: data)
            if let avatar = result["avatar"] as? String {
                activeGroup?["avatar"] = avatar
            }
            await reloadGroupChat()
            groupProfileError = "Qrup şəkli yeniləndi."
        } catch {
            groupProfileError = error.localizedDescription
        }
    }

    @MainActor
    private func saveActiveGroupSettings() async {
        guard let id = activeGroup?["id"] as? Int else { return }

        let role = activeGroup?["role"] as? String ?? "member"
        var settings: [String: Any] = [
            "call_permission": groupSettingsCallPermission
        ]

        if role == "owner" {
            let name = groupSettingsName.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (2...40).contains(name.count) else {
                groupSettingsError = "Qrup adı 2–40 simvol olmalıdır."
                return
            }
            settings["name"] = name
            settings["messages_enabled"] = groupSettingsMessagesEnabled
        }

        groupSettingsBusy = true
        groupSettingsError = ""
        defer { groupSettingsBusy = false }

        do {
            try await R2TAPI.updateGroupSettings(id, settings: settings)
            await reloadGroupChat()
            await loadGroups()
            showGroupSettings = false
        } catch {
            groupSettingsError = error.localizedDescription
        }
    }


    @MainActor
    private func renewActiveGroupInvite() async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupProfileError = ""
        do {
            let result = try await R2TAPI.renewGroupInvite(id)
            if let link = result["invite_link"] as? String {
                activeGroup?["invite_link"] = link
            }
            if let token = result["invite_token"] as? String {
                activeGroup?["invite_token"] = token
            }
            groupProfileError = "Dəvət linki yeniləndi."
            await loadGroups()
        } catch {
            groupProfileError = error.localizedDescription
        }
    }

    @MainActor
    private func promoteActiveGroupMember(_ userId: Int) async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupProfileError = ""
        do {
            try await R2TAPI.promoteGroupMember(id, userId: userId)
            await reloadGroupChat()
            groupProfileError = "Üzv admin edildi."
        } catch {
            groupProfileError = error.localizedDescription
        }
    }

    @MainActor
    private func removeActiveGroupMember(_ userId: Int) async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupProfileError = ""
        do {
            try await R2TAPI.removeGroupMember(id, userId: userId)
            pendingGroupMemberId = nil
            await reloadGroupChat()
            groupProfileError = "Üzv qrupdan çıxarıldı."
        } catch {
            groupProfileError = error.localizedDescription
        }
    }


    @MainActor
    private func leaveActiveGroup() async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupDestructiveActionBusy = true
        groupDestructiveActionError = ""
        defer { groupDestructiveActionBusy = false }

        do {
            try await R2TAPI.leaveGroup(id)
            showGroupProfile = false
            showGroupChat = false
            activeGroup = nil
            activeGroupMembers = []
            activeGroupMessages = []
            await loadGroups()
        } catch {
            groupDestructiveActionError = error.localizedDescription
        }
    }

    @MainActor
    private func deleteActiveGroup() async {
        guard let id = activeGroup?["id"] as? Int else { return }
        groupDestructiveActionBusy = true
        groupDestructiveActionError = ""
        defer { groupDestructiveActionBusy = false }

        do {
            try await R2TAPI.deleteGroup(id)
            showGroupProfile = false
            showGroupChat = false
            activeGroup = nil
            activeGroupMembers = []
            activeGroupMessages = []
            await loadGroups()
        } catch {
            groupDestructiveActionError = error.localizedDescription
        }
    }

    private func loadGroups() async {
        groupsLoading = true
        groupsError = ""
        defer { groupsLoading = false }
        do {
            groups = try await R2TAPI.groups()
        } catch {
            groupsError = error.localizedDescription
        }
    }

    @MainActor
    private func createGroupNow() async {
        let name = newGroupName.trimmingCharacters(in: .whitespacesAndNewlines)
        let description = newGroupDescription.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (2...50).contains(name.count) else {
            groupActionError = "Qrup adı 2–50 simvol olmalıdır."
            return
        }
        groupActionBusy = true
        groupActionError = ""
        defer { groupActionBusy = false }
        do {
            _ = try await R2TAPI.createGroup(name: name, description: description)
            showCreateGroup = false
            await loadGroups()
        } catch {
            groupActionError = error.localizedDescription
        }
    }

    @MainActor
    private func joinGroupNow() async {
        let code = inviteCode.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !code.isEmpty else {
            groupActionError = "Dəvət kodunu daxil et."
            return
        }
        groupActionBusy = true
        groupActionError = ""
        defer { groupActionBusy = false }
        do {
            try await R2TAPI.joinGroup(inviteToken: code)
            showJoinGroup = false
            await loadGroups()
        } catch {
            groupActionError = error.localizedDescription
        }
    }

    private var messagesPlaceholder: some View {
        PrivateChatsView(
            currentUser: currentUser,
            background: background,
            panel: panel,
            neonBlue: neonBlue,
            directChatUserID: directChatUserID
        )
    }

    private var profileView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text(localization.text("profile"))
                        .font(.system(size: 27, weight: .bold))
                    Spacer()
                    HStack(spacing: 10) {
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(neonBlue)
                                .padding(11)
                                .background(panel)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)

                        Button(action: logout) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(.red)
                                .padding(11)
                                .background(panel)
                                .clipShape(Circle())
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 18)
                .padding(.bottom, 16)

                ZStack(alignment: .bottomLeading) {
                    profileImageURL(currentUser["cover"] as? String)
                        .frame(height: 170)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .background(
                            LinearGradient(
                                colors: [neonBlue.opacity(0.65), panel, background],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    LinearGradient(
                        colors: [.clear, background.opacity(0.85)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 65)
                }
                .clipShape(RoundedRectangle(cornerRadius: 18))
                .padding(.horizontal, 14)

                HStack(alignment: .top, spacing: 13) {
                    profileImageURL(currentUser["avatar"] as? String)
                        .frame(width: 82, height: 82)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(background, lineWidth: 5))
                        .background(Circle().fill(panel))
                        .offset(y: -34)
                        .padding(.bottom, -30)

                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 5) {
                            Text(currentUser["name"] as? String
                                 ?? currentUser["username"] as? String
                                 ?? "R2T istifadəçisi")
                                .font(.system(size: 20, weight: .bold))
                                .lineLimit(2)

                            if currentUser["verified"] as? Bool == true {
                                Image(systemName: "checkmark.seal.fill")
                                    .foregroundStyle(neonBlue)
                            }
                        }

                        if let username = currentUser["username"] as? String {
                            Text("@\(username)")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(neonBlue)
                        }

                        HStack(spacing: 6) {
                            if currentUser["is_developer"] as? Bool == true {
                                profileBadge("DEVELOPER", color: .red)
                            }
                            if currentUser["is_fans"] as? Bool == true {
                                profileBadge("FANS", color: Color(red: 1, green: 0.29, blue: 0.51))
                            }
                        }

                        let bio = (currentUser["bio"] as? String ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !bio.isEmpty {
                            Text(bio)
                                .font(.system(size: 14))
                                .fixedSize(horizontal: false, vertical: true)
                                .padding(.top, 2)
                        }

                        if let created = currentUser["created_at"] as? String,
                           !created.isEmpty {
                            Label(localization.text("account_created") + " · \(profileDate(created))",
                                  systemImage: "calendar")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.55))
                                .padding(.top, 3)
                        }
                    }

                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 20)
                .padding(.top, 3)

                HStack(spacing: 12) {
                    profileStat("İzləyici", count: followerTotal)
                    profileStat(localization.text("profile_following"), count: followingTotal)
                }
                .padding(.horizontal, 18)
                .padding(.top, 12)

                Button {
                    editName = currentUser["name"] as? String ?? ""
                    editUsername = currentUser["username"] as? String ?? ""
                    editBio = currentUser["bio"] as? String ?? ""
                    showEditProfile = true
                } label: {
                    Text(localization.text("edit_profile"))
                        .font(.system(size: 14, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(panel)
                        .overlay(
                            RoundedRectangle(cornerRadius: 22)
                                .stroke(.white.opacity(0.18), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 18)
                .padding(.top, 15)

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 18)
                        .padding(.top, 6)
                }

                VStack(spacing: 0) {
                    profileInfo(localization.text("profile_email"), value: currentUser["email"] as? String ?? "—")
                    Divider().overlay(.white.opacity(0.08))
                    profileInfo(localization.text("profile_username"), value: currentUser["username"] as? String ?? "—")
                }
                .padding(.horizontal, 15)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 14)
                .padding(.top, 18)

                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text(localization.text("profile_posts"))
                            .font(.system(size: 19, weight: .bold))
                        Spacer()
                        Button {
                            Task { await loadMyProfilePosts() }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(neonBlue)
                                .padding(9)
                                .background(panel)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }

                    HStack(spacing: 10) {
                        profilePostTab(localization.text("profile_tab_posts"), index: 0)
                        profilePostTab(localization.text("profile_tab_reposts"), index: 1)
                    }

                    if myProfilePostsLoading {
                        ProgressView(localization.text("loading_posts"))
                            .tint(neonBlue)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 20)
                    } else if !myProfilePostsError.isEmpty {
                        Text(myProfilePostsError)
                            .font(.footnote)
                            .foregroundStyle(.red)
                        Button(localization.text("retry")) {
                            Task { await loadMyProfilePosts() }
                        }
                        .foregroundStyle(neonBlue)
                    } else {
                        let items = myProfileSection == 0 ? myProfilePosts : myProfileReposts
                        if items.isEmpty {
                            Text(myProfileSection == 0
                                 ? "Hələ paylaşım yoxdur."
                                 : "Hələ təkrar paylaşım yoxdur.")
                                .font(.system(size: 13))
                                .foregroundStyle(.white.opacity(0.55))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 14)
                        } else {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(items.enumerated()), id: \.offset) { _, post in
                                    profilePostCard(post)
                                    Divider().overlay(.white.opacity(0.08))
                                }
                            }
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .padding(.bottom, 28)
        }
        .task {
            if currentUser.isEmpty {
                await refreshProfile()
            }
            await loadProfileCounts()
            await loadMyProfilePosts()
        }
        .sheet(isPresented: $showEditProfile) {
            editProfileSheet
                .preferredColorScheme(.dark)
        }
    }

    private var settingsView: some View {
        NavigationStack {
            List {
                Section(localization.text("account")) {
                    settingsInfoRow(
                        "İstifadəçi adı",
                        value: "@\((currentUser["username"] as? String) ?? "user")",
                        icon: "at"
                    )
                    settingsInfoRow(
                        localization.text("account_email_label"),
                        value: (currentUser["email"] as? String) ?? localization.text("not_shown"),
                        icon: "envelope"
                    )
                    Button(localization.text("edit_profile")) {
                        showSettings = false
                        showEditProfile = true
                    }
                }

                Section(localization.text("app_section")) {
                    Toggle(localization.text("button_sounds"), isOn: $settingsSounds)
                        .onChange(of: settingsSounds) { value in
                            UserDefaults.standard.set(value, forKey: "r2t_ui_sounds")
                        }

                    settingsInfoRow(localization.text("appearance"), value: localization.text("dark_mode"), icon: "moon.stars")
                    Button {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    } label: {
                        HStack {
                            Label(localization.text("language"), systemImage: "globe")
                            Spacer()
                            Text(localization.language.title)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .tint(neonBlue)
                }

                Section(localization.text("email_notifications_section")) {
                    Toggle(
                        localization.text("email_notifications_title"),
                        isOn: Binding(
                            get: { settingsEmailNotificationsEnabled },
                            set: { value in
                                Task { await updateSettingsEmailNotifications(value) }
                            }
                        )
                    )
                    .disabled(settingsEmailNotificationsLoading || settingsEmailNotificationsSaving)

                    Text(localization.text("email_notifications_description"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if settingsEmailNotificationsLoading || settingsEmailNotificationsSaving {
                        ProgressView()
                    }

                    if !settingsEmailNotificationsError.isEmpty {
                        Text(settingsEmailNotificationsError)
                            .foregroundStyle(.red)
                    }
                }

                Section(localization.text("privacy_section")) {
                    Toggle(localization.text("message_privacy"), isOn: Binding(
                        get: { settingsPrivacyEnabled },
                        set: { value in
                            Task { await updateSettingsPrivacy(value) }
                        }
                    ))
                    .disabled(settingsPrivacyLoading || settingsPrivacySaving)

                    if settingsPrivacyLoading || settingsPrivacySaving {
                        ProgressView()
                    }

                    if !settingsPrivacyError.isEmpty {
                        Text(settingsPrivacyError)
                            .foregroundStyle(.red)
                    }

                    Button(localization.text("refresh_privacy")) {
                        Task { await loadSettingsPrivacy() }
                    }
                }

                Section {
                    Button(localization.text("logout"), role: .destructive) {
                        showSettings = false
                        logout()
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(background)
            .navigationTitle(localization.text("settings"))
            .navigationBarTitleDisplayMode(.inline)
            .task {
                settingsSounds = UserDefaults.standard.object(forKey: "r2t_ui_sounds") as? Bool ?? true
                await loadSettingsEmailNotifications()
                await loadSettingsPrivacy()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func settingsSectionTitle(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 17, weight: .bold))
            .foregroundStyle(neonBlue)
            .padding(.top, 4)
    }

    private func settingsInfoRow(_ title: String, value: String, icon: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundStyle(neonBlue)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.system(size: 13)).foregroundStyle(.white.opacity(0.6))
                Text(value).font(.system(size: 14, weight: .medium)).textSelection(.enabled)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
    }

    @MainActor
    private func loadSettingsPrivacy() async {
        settingsPrivacyLoading = true
        settingsPrivacyError = ""
        defer { settingsPrivacyLoading = false }
        do {
            settingsPrivacyEnabled = try await R2TAPI.messagePrivacy()
        } catch {
            settingsPrivacyError = error.localizedDescription
        }
    }

    @MainActor
    private func updateSettingsPrivacy(_ enabled: Bool) async {
        let previous = settingsPrivacyEnabled
        settingsPrivacyEnabled = enabled
        settingsPrivacySaving = true
        settingsPrivacyError = ""
        defer { settingsPrivacySaving = false }
        do {
            settingsPrivacyEnabled = try await R2TAPI.setMessagePrivacy(enabled)
        } catch {
            settingsPrivacyEnabled = previous
            settingsPrivacyError = error.localizedDescription
        }
    }


    // R2T_IOS_EMAIL_NOTIFICATIONS_V1
    @MainActor
    private func loadSettingsEmailNotifications() async {
        settingsEmailNotificationsLoading = true
        settingsEmailNotificationsError = ""
        defer { settingsEmailNotificationsLoading = false }

        do {
            let settings = try await R2TAPI.emailNotificationSettings()
            settingsEmailNotificationsEnabled = settings.enabled

            let appLanguage = R2TLocalization.shared.language.rawValue
            if settings.language != appLanguage {
                settingsEmailNotificationsEnabled =
                    try await R2TAPI.setEmailNotificationSettings(
                        settings.enabled,
                        language: appLanguage
                    )
            }
        } catch {
            settingsEmailNotificationsError = error.localizedDescription
        }
    }

    @MainActor
    private func updateSettingsEmailNotifications(_ enabled: Bool) async {
        let previous = settingsEmailNotificationsEnabled
        settingsEmailNotificationsEnabled = enabled
        settingsEmailNotificationsSaving = true
        settingsEmailNotificationsError = ""
        defer { settingsEmailNotificationsSaving = false }

        do {
            settingsEmailNotificationsEnabled =
                try await R2TAPI.setEmailNotificationSettings(
                    enabled,
                    language: R2TLocalization.shared.language.rawValue
                )
        } catch {
            settingsEmailNotificationsEnabled = previous
            settingsEmailNotificationsError = error.localizedDescription
        }
    }

    private func profilePostCard(_ post: [String: Any]) -> some View {
        let name = post["name"] as? String ?? post["username"] as? String ?? "R2T istifadəçisi"
        let username = post["username"] as? String ?? "user"
        let content = post["content"] as? String ?? ""
        let verified = post["verified"] as? Bool ?? false
        let id = post["id"] as? Int ?? 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 9) {
                Circle()
                    .fill(neonBlue.opacity(0.18))
                    .frame(width: 38, height: 38)
                    .overlay {
                        if let avatar = post["avatar"] as? String, !avatar.isEmpty {
                            profileImageURL(avatar)
                                .frame(width: 38, height: 38)
                                .clipShape(Circle())
                        } else {
                            Text(String(name.prefix(1)).uppercased())
                                .foregroundStyle(neonBlue)
                        }
                    }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 4) {
                        Text(name).font(.system(size: 14, weight: .bold))
                        if verified {
                            Image(systemName: "checkmark.seal.fill")
                                .foregroundStyle(neonBlue)
                        }
                    }
                    Text("@\(username)")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.55))
                }
                Spacer()
                Menu {
                    ShareLink(item: "https://share.r2t.lat/p/\(id)") {
                        Label(localization.text("share"), systemImage: "square.and.arrow.up")
                    }
                    Button {
                        UIPasteboard.general.string = "https://share.r2t.lat/p/\(id)"
                    } label: {
                        Label(localization.text("copy_link"), systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(.white.opacity(0.7))
                        .padding(8)
                }
            }

            Text(content)
                .font(.system(size: 15))
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 0) {
                Label("\(post["likes"] as? Int ?? 0)", systemImage: post["liked"] as? Bool == true ? "heart.fill" : "heart")
                    .foregroundStyle(post["liked"] as? Bool == true ? .red : .white.opacity(0.8))
                Spacer()
                Label("\(post["comments"] as? Int ?? 0)", systemImage: "bubble.right")
                    .foregroundStyle(.white.opacity(0.8))
                Spacer()
                Label("\(post["reposts"] as? Int ?? 0)", systemImage: "arrow.2.squarepath")
                    .foregroundStyle(post["reposted"] as? Bool == true ? neonBlue : .white.opacity(0.8))
            }
            .font(.system(size: 13, weight: .medium))
            .padding(.top, 5)
        }
        .padding(15)
        .background(background)
    }

    private func profilePostTab(_ title: String, index: Int) -> some View {
        Button {
            myProfileSection = index
        } label: {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(myProfileSection == index ? .white : .white.opacity(0.6))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(myProfileSection == index ? neonBlue.opacity(0.25) : panel)
                .clipShape(Capsule())
        }
        .buttonStyle(.plain)
    }







    @MainActor
    private func loadMyProfilePosts() async {
        let id = (currentUser["id"] as? Int)
            ?? (currentUser["id"] as? NSNumber)?.intValue
            ?? 0
        guard id > 0 else {
            myProfilePostsError = "Profil ID-si tapılmadı."
            return
        }

        myProfilePostsLoading = true
        myProfilePostsError = ""
        defer { myProfilePostsLoading = false }

        do {
            let result = try await R2TAPI.userProfilePosts(id)
            myProfilePosts = result.posts
            myProfileReposts = result.reposts
        } catch {
            myProfilePostsError = error.localizedDescription
        }
    }

    private var otherProfileView: some View {
        NavigationStack {
            ScrollView {
                if otherProfileLoading {
                    ProgressView("Profil yüklənir…")
                        .tint(neonBlue)
                        .padding(40)
                } else if !otherProfileError.isEmpty && otherProfile.isEmpty {
                    VStack(spacing: 12) {
                        Text(otherProfileError)
                            .foregroundStyle(.white.opacity(0.75))
                        Button(localization.text("retry")) {
                            Task { await loadOtherProfile(otherProfileID) }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding(30)
                } else {
                    VStack(alignment: .leading, spacing: 14) {
                        ZStack(alignment: .bottomLeading) {
                            profileImageURL(otherProfile["cover"] as? String)
                                .frame(height: 160)
                                .frame(maxWidth: .infinity)
                                .clipped()
                                .background(panel)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 18))

                        HStack(alignment: .top, spacing: 12) {
                            profileImageURL(otherProfile["avatar"] as? String)
                                .frame(width: 76, height: 76)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(background, lineWidth: 4))

                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 5) {
                                    Text(otherProfile["name"] as? String
                                         ?? otherProfile["username"] as? String
                                         ?? "R2T istifadəçisi")
                                        .font(.system(size: 20, weight: .bold))
                                    if otherProfile["verified"] as? Bool == true {
                                        Image(systemName: "checkmark.seal.fill")
                                            .foregroundStyle(neonBlue)
                                    }
                                }
                                Text("@\(otherProfile["username"] as? String ?? "user")")
                                    .font(.subheadline)
                                    .foregroundStyle(neonBlue)

                                HStack(spacing: 6) {
                                    if otherProfile["is_developer"] as? Bool == true {
                                        profileBadge("DEVELOPER", color: .red)
                                    }
                                    if otherProfile["is_fans"] as? Bool == true {
                                        profileBadge("FANS", color: Color(red: 1, green: 0.29, blue: 0.51))
                                    }
                                }
                            }
                        }

                        let bio = (otherProfile["bio"] as? String ?? "")
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !bio.isEmpty {
                            Text(bio)
                                .font(.system(size: 14))
                        }

                        HStack(spacing: 10) {
                            profileStat("Paylaşım", count: otherProfilePosts.count)
                            profileStat("Repost", count: otherProfileReposts.count)
                        }

                        if (otherProfile["id"] as? Int) != (currentUser["id"] as? Int) {
                            Button {
                                Task { await toggleOtherProfileFollow() }
                            } label: {
                                HStack {
                                    if otherProfileBusy {
                                        ProgressView().tint(.white)
                                    } else {
                                        Text(otherProfileFollowing ? "İzləmədən çıx" : "İzlə")
                                            .fontWeight(.semibold)
                                    }
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(otherProfileFollowing ? panel : neonBlue)
                                .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(otherProfileBusy)
                        }

                        if (otherProfile["id"] as? Int
                        ?? (otherProfile["id"] as? NSNumber)?.intValue ?? 0) > 0,
                       (otherProfile["id"] as? Int
                        ?? (otherProfile["id"] as? NSNumber)?.intValue ?? 0)
                        != (currentUser["id"] as? Int
                        ?? (currentUser["id"] as? NSNumber)?.intValue ?? 0) {
                        Button {
                            directChatUserID = (otherProfile["id"] as? Int)
                                ?? (otherProfile["id"] as? NSNumber)?.intValue ?? 0
                            showOtherProfile = false
                            selectedTab = 1
                        } label: {
                            Label("Mesaj göndər", systemImage: "bubble.left.fill")
                                .fontWeight(.semibold)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 12)
                                .background(neonBlue)
                                .foregroundStyle(.white)
                                .clipShape(Capsule())
                        }
                        .buttonStyle(.plain)
                    }

                    Text(localization.text("posts"))
                            .font(.title3.bold())
                            .padding(.top, 8)

                        if otherProfilePosts.isEmpty {
                            Text(localization.text("no_posts"))
                                .foregroundStyle(.white.opacity(0.55))
                        } else {
                            ForEach(Array(otherProfilePosts.enumerated()), id: \.offset) { _, post in
                                VStack(alignment: .leading, spacing: 8) {
                                    Text(post["content"] as? String ?? "")
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                    HStack {
                                        Label("\(post["likes"] as? Int ?? 0)", systemImage: "heart")
                                        Label("\(post["comments"] as? Int ?? 0)", systemImage: "bubble.right")
                                        Label("\(post["reposts"] as? Int ?? 0)", systemImage: "arrow.2.squarepath")
                                    }
                                    .font(.caption)
                                    .foregroundStyle(.white.opacity(0.6))
                                }
                                .padding(14)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(panel)
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }

                        if !otherProfileReposts.isEmpty {
                            Text(localization.text("reposts"))
                                .font(.title3.bold())
                                .padding(.top, 8)
                            ForEach(Array(otherProfileReposts.enumerated()), id: \.offset) { _, post in
                                Text(post["content"] as? String ?? "")
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(14)
                                    .background(panel)
                                    .clipShape(RoundedRectangle(cornerRadius: 14))
                            }
                        }
                    }
                    .padding(16)
                }
            }
            .background(background)
            .navigationTitle(localization.text("profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(localization.text("close")) { showOtherProfile = false }
                }
            }
            .task(id: otherProfileID) {
                if otherProfileID > 0 && otherProfile.isEmpty {
                    await loadOtherProfile(otherProfileID)
                }
            }
        }
    }

    @MainActor
    private func openOtherProfile(_ id: Int) {
        guard id > 0 else { return }
        let myID = (currentUser["id"] as? Int)
            ?? (currentUser["id"] as? NSNumber)?.intValue
        if myID == id {
            showOtherProfile = false
            selectedTab = 3
            return
        }
        otherProfileID = id
        otherProfile = [:]
        otherProfilePosts = []
        otherProfileReposts = []
        otherProfileError = ""
        otherProfileFollowing = false
        showOtherProfile = true
        Task { await loadOtherProfile(id) }
    }

    @MainActor
    private func loadOtherProfile(_ id: Int) async {
        guard id > 0 else { return }
        otherProfileLoading = true
        otherProfileError = ""
        defer { otherProfileLoading = false }
        do {
            async let userTask = R2TAPI.userProfile(id)
            async let postsTask = R2TAPI.userProfilePosts(id)
            async let followTask = R2TAPI.isFollowingUser(id)

            let user = try await userTask
            let result = try await postsTask
            let following = try await followTask

            otherProfile = user
            otherProfilePosts = result.posts
            otherProfileReposts = result.reposts
            otherProfileFollowing = following
        } catch {
            otherProfileError = error.localizedDescription
        }
    }

    @MainActor
    private func toggleOtherProfileFollow() async {
        guard otherProfileID > 0, !otherProfileBusy else { return }
        otherProfileBusy = true
        defer { otherProfileBusy = false }
        do {
            if otherProfileFollowing {
                try await R2TAPI.unfollowUser(otherProfileID)
                otherProfileFollowing = false
            } else {
                let result = try await R2TAPI.toggleFollowUser(otherProfileID)
                otherProfileFollowing = result["following"] as? Bool ?? true
            }
        } catch {
            otherProfileError = error.localizedDescription
        }
    }

    private var editProfileSheet: some View {
        NavigationStack {
            Form {
                Section(localization.text("profile_images")) {
                    PhotosPicker(selection: $selectedAvatarItem, matching: .images) {
                        Label(localization.text("avatar_select"), systemImage: "person.crop.circle")
                    }
                    PhotosPicker(selection: $selectedCoverItem, matching: .images) {
                        Label(localization.text("cover_select"), systemImage: "photo")
                    }
                    Text(localization.text("save_after_image"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section(localization.text("information")) {
                    TextField(localization.text("name"), text: $editName)
                        .textInputAutocapitalization(.words)
                    TextField(localization.text("username"), text: $editUsername)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextEditor(text: $editBio)
                        .frame(minHeight: 90)
                    Text("\(editBio.count)/300")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !statusMessage.isEmpty {
                    Section {
                        Text(statusMessage)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(background)
            .navigationTitle(localization.text("edit_profile"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.text("cancel")) {
                        showEditProfile = false
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(profileSaving ? "Saxlanır…" : "Saxla") {
                        Task { await saveProfileChanges() }
                    }
                    .disabled(profileSaving)
                }
            }
            .onChange(of: selectedAvatarItem) { item in
                Task { await uploadSelectedImage(item, cover: false) }
            }
            .onChange(of: selectedCoverItem) { item in
                Task { await uploadSelectedImage(item, cover: true) }
            }
        }
    }

    @MainActor
    private func saveProfileChanges() async {
        let name = editName.trimmingCharacters(in: .whitespacesAndNewlines)
        let username = editUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let bio = String(editBio.prefix(300))

        guard !name.isEmpty else {
            statusMessage = "Ad boş ola bilməz."
            return
        }
        guard username.range(of: "^[a-z0-9_]{3,24}$", options: .regularExpression) != nil else {
            statusMessage = "İstifadəçi adı 3–24 simvol olmalı, yalnız kiçik hərf, rəqəm və _ işlənməlidir."
            return
        }

        profileSaving = true
        defer { profileSaving = false }

        do {
            let result = try await R2TAPI.updateProfile(name: name, username: username, bio: bio)
            if let user = result["user"] as? [String: Any] {
                currentUser = user
            } else {
                await refreshProfile()
            }
            statusMessage = "Profil uğurla yeniləndi."
            showEditProfile = false
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func uploadSelectedImage(_ item: PhotosPickerItem?, cover: Bool) async {
        guard let item else { return }
        do {
            guard let data = try await item.loadTransferable(type: Data.self),
                  !data.isEmpty else {
                statusMessage = "Şəkil oxunmadı."
                return
            }

            let mime: String
            let ext: String

            if data.starts(with: Data("GIF87a".utf8)) || data.starts(with: Data("GIF89a".utf8)) {
                mime = "image/gif"; ext = "gif"
            } else if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) {
                mime = "image/png"; ext = "png"
            } else if data.starts(with: [0xFF, 0xD8, 0xFF]) {
                mime = "image/jpeg"; ext = "jpg"
            } else {
                let type = item.supportedContentTypes.first
                mime = type?.preferredMIMEType ?? "image/jpeg"
                ext = type?.preferredFilenameExtension ?? "jpg"
            }

            let result = try await R2TAPI.uploadProfileImage(
                data, cover: cover, mimeType: mime, fileExtension: ext
            )

            if let user = result["user"] as? [String: Any] {
                currentUser = user
            } else {
                await refreshProfile()
            }
            statusMessage = cover ? "Cover yükləndi." : "Avatar yükləndi."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadProfileCounts() async {
        guard let id = currentUser["id"] as? Int else { return }
        do {
            async let followers = R2TAPI.followerCount(id)
            async let following = R2TAPI.followingCount(id)
            followerTotal = try await followers
            followingTotal = try await following
        } catch {
            // Profilin qalan hissəsi sayğac xətasına görə bloklanmır.
        }
    }


    private func profileStat(_ title: String, count: Int) -> some View {
        VStack(spacing: 5) {
            Text("\(count)")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(.white)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder
    private func profileImageURL(_ raw: String?) -> some View {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let urlString: String? = {
            guard !value.isEmpty else { return nil }
            if value.hasPrefix("https://") || value.hasPrefix("http://") {
                return value
            }
            return "https://api.r2t.lat" + (value.hasPrefix("/") ? value : "/" + value)
        }()

        if let urlString, let url = URL(string: urlString) {
            RemoteProfileImage(url: url)
        } else {
            ZStack {
                panel
                Image(systemName: "person.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(neonBlue)
            }
        }
    }

    private func profileBadge(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }

    private func profileDate(_ value: String) -> String {
        let prefix = String(value.prefix(10))
        let input = DateFormatter()
        input.locale = Locale(identifier: "en_US_POSIX")
        input.dateFormat = "yyyy-MM-dd"
        guard let date = input.date(from: prefix) else { return prefix }
        let output = DateFormatter()
        output.dateFormat = "dd.MM.yyyy"
        return output.string(from: date)
    }

    @MainActor
    private func refreshProfile() async {
        do {
            currentUser = try await R2TAPI.currentUser()
        } catch {
            statusMessage = error.localizedDescription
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


    private var registrationView: some View {
        NavigationView {
            Form {
                Section(localization.text("registration_personal")) {
                    TextField(localization.text("full_name"), text: $registerName)
                        .textContentType(.name)

                    TextField(localization.text("username"), text: $registerUsername)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .textContentType(.username)
                }

                Section(localization.text("registration_account")) {
                    TextField(localization.text("registration_email"), text: $registerEmail)
                        .keyboardType(.emailAddress)
                        .textContentType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField(localization.text("registration_password"), text: $registerPassword)
                        .textContentType(.newPassword)
                }

                if !registrationStatus.isEmpty {
                    Section {
                        Text(registrationStatus)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button {
                        Task { await registerNow() }
                    } label: {
                        HStack {
                            Spacer()
                            if registrationBusy {
                                ProgressView()
                            } else {
                                Text(localization.text("register_button"))
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(registrationBusy)
                }

                Section {
                    Text(localization.text("registration_instructions"))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(background)
            .navigationTitle(localization.text("registration"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.text("close")) {
                        showRegisterSheet = false
                    }
                }
            }
        }
    }

    private var verificationView: some View {
        NavigationView {
            Form {
                Section(localization.text("email_verification")) {
                    Text(localization.text("verification_sent"))
                    Text(verificationEmail)
                        .fontWeight(.semibold)

                    TextField(localization.text("verification_code_placeholder"), text: $verificationCode)
                        .keyboardType(.numberPad)
                        .textContentType(.oneTimeCode)
                        .onChange(of: verificationCode) { newValue in
                            verificationCode = String(
                                newValue.filter { $0.isNumber }.prefix(6)
                            )
                        }
                }

                if !verificationStatus.isEmpty {
                    Section {
                        Text(verificationStatus)
                            .foregroundStyle(
                                verificationStatus.contains("uğurla")
                                    ? .green : .red
                            )
                    }
                }

                Section {
                    Button {
                        Task { await verifyRegistrationCode() }
                    } label: {
                        HStack {
                            Spacer()
                            if verificationBusy {
                                ProgressView()
                            } else {
                                Text(localization.text("verify_code_button"))
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(verificationBusy || verificationCode.count != 6)

                    Button(localization.text("resend_code")) {
                        Task { await resendRegistrationCode() }
                    }
                    .disabled(verificationBusy)
                }
            }
            .scrollContentBackground(.hidden)
            .background(background)
            .navigationTitle(localization.text("email_verification"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(localization.text("close")) {
                        showVerifySheet = false
                    }
                }
            }
        }
    }

    @MainActor
    private func registerNow() async {
        let cleanEmail = registerEmail
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
        let username = registerUsername
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "@", with: "")
        let name = registerName.trimmingCharacters(in: .whitespacesAndNewlines)

        guard cleanEmail.contains("@"),
              cleanEmail.split(separator: "@").count == 2 else {
            registrationStatus = localization.text("invalid_email")
            return
        }

        guard username.range(
            of: "^[a-z0-9_]{3,24}$",
            options: .regularExpression
        ) != nil else {
            registrationStatus = localization.text("invalid_username")
            return
        }

        guard registerPassword.count >= 8 else {
            registrationStatus = localization.text("password_too_short")
            return
        }

        guard !name.isEmpty else {
            registrationStatus = localization.text("name_required")
            return
        }

        registrationBusy = true
        registrationStatus = ""
        defer { registrationBusy = false }

        do {
            let result = try await R2TAPI.register(
                email: cleanEmail,
                username: username,
                password: registerPassword,
                name: name
            )

            guard result["verificationRequired"] as? Bool == true else {
                registrationStatus = result["error"] as? String
                    ?? localization.text("registration_failed")
                return
            }

            verificationEmail = result["email"] as? String ?? cleanEmail
            verificationCode = ""
            verificationStatus = ""
            showRegisterSheet = false
            showVerifySheet = true
        } catch {
            registrationStatus = error.localizedDescription
        }
    }

    @MainActor
    private func verifyRegistrationCode() async {
        guard verificationCode.count == 6 else {
            verificationStatus = localization.text("verification_code_required")
            return
        }

        verificationBusy = true
        verificationStatus = ""
        defer { verificationBusy = false }

        do {
            let result = try await R2TAPI.verifyEmail(
                email: verificationEmail,
                code: verificationCode
            )

            guard let token = result["token"] as? String, !token.isEmpty else {
                verificationStatus = result["error"] as? String
                    ?? localization.text("verification_token_missing")
                return
            }

            currentUser = try await R2TAPI.currentUser()
            isLoggedIn = true
            selectedTab = 0
            showVerifySheet = false
            password = ""
            statusMessage = ""
            await loadMessages()
        } catch {
            verificationStatus = error.localizedDescription
        }
    }

    @MainActor
    private func resendRegistrationCode() async {
        verificationBusy = true
        verificationStatus = ""
        defer { verificationBusy = false }

        do {
            _ = try await R2TAPI.resendVerification(email: verificationEmail)
            verificationStatus = "Yeni təsdiq kodu göndərildi."
        } catch {
            verificationStatus = error.localizedDescription
        }
    }

    @MainActor

    private func startGoogleSignIn() {
        guard let scene = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .first(where: { $0.activationState == .foregroundActive }),
              let root = scene.windows.first(where: { $0.isKeyWindow })?.rootViewController
        else {
            statusMessage = "Google giriş pəncərəsini açmaq mümkün olmadı."
            return
        }

        statusMessage = ""
        isLoading = true

        GIDSignIn.sharedInstance.configuration = GIDConfiguration(
            clientID: "604284205800-k5bh53v3bi25oa188rdept7gnoteacs4.apps.googleusercontent.com",
            serverClientID: "604284205800-50t8gftd0gjanq5rf43cm65upst539oc.apps.googleusercontent.com"
        )

        GIDSignIn.sharedInstance.signIn(withPresenting: root) { result, error in
            Task { @MainActor in
                guard let result else {
                    self.isLoading = false
                    self.statusMessage = error?.localizedDescription
                        ?? "Google ilə giriş tamamlanmadı."
                    return
                }

                guard let idToken = result.user.idToken?.tokenString else {
                    self.isLoading = false
                    self.statusMessage = "Google ID token alınmadı."
                    return
                }

                await self.finishGoogleLogin(idToken: idToken)
            }
        }
    }

    @MainActor
    private func finishGoogleLogin(idToken: String) async {
        defer { isLoading = false }

        do {
            _ = try await R2TAPI.googleLogin(idToken: idToken)
            currentUser = try await R2TAPI.currentUser()
            isLoggedIn = true
            selectedTab = 0
            await loadMessages()
        } catch {
            statusMessage = error.localizedDescription
        }
    }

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

private struct PrivateChatsView: View {

    @ViewBuilder
    private func profileImageURL(_ raw: String?) -> some View {
        let value = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let urlString: String? = {
            guard !value.isEmpty else { return nil }
            if value.hasPrefix("https://") || value.hasPrefix("http://") {
                return value
            }
            return "https://api.r2t.lat" + (value.hasPrefix("/") ? value : "/" + value)
        }()

        if let urlString, let url = URL(string: urlString) {
            AsyncImage(url: url) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                ZStack {
                    panel
                    Image(systemName: "person.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(neonBlue)
                }
            }
        } else {
            ZStack {
                panel
                Image(systemName: "person.fill")
                    .font(.system(size: 34))
                    .foregroundStyle(neonBlue)
            }
        }
    }

    private func profileBadge(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }


    let currentUser: [String: Any]
    let background: Color
    let panel: Color
    let neonBlue: Color

    let directChatUserID: Int
    @State private var conversations: [[String: Any]] = []
    @State private var loading = false
    @State private var error = ""
    @State private var search = ""
    @State private var selectedUser: [String: Any]?

    private var filtered: [[String: Any]] {
        guard !search.isEmpty else { return conversations }
        return conversations.filter { item in
            let name = (item["name"] as? String)
                ?? (item["username"] as? String) ?? ""
            let username = item["username"] as? String ?? ""
            let last = (item["lastMessage"] as? String)
                ?? (item["last_message"] as? String)
                ?? (item["message"] as? String) ?? ""
            return name.localizedCaseInsensitiveContains(search)
                || username.localizedCaseInsensitiveContains(search)
                || last.localizedCaseInsensitiveContains(search)
        }
    }

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Şəxsi çatlar")
                    .font(.system(size: 27, weight: .bold))
                Spacer()
                Button {
                    Task { await loadChats() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .foregroundStyle(neonBlue)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 18)

            TextField("Söhbətlərdə axtar...", text: $search)
                .padding(13)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 13))
                .padding(.horizontal, 16)

            if loading && conversations.isEmpty {
                Spacer()
                ProgressView("Söhbətlər yüklənir...")
                Spacer()
            } else if !error.isEmpty && conversations.isEmpty {
                Spacer()
                Text(error)
                    .foregroundStyle(.red)
                    .multilineTextAlignment(.center)
                    .padding()
                Button("Yenidən yoxla") {
                    Task { await loadChats() }
                }
                Spacer()
            } else if filtered.isEmpty {
                Spacer()
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .font(.system(size: 42))
                    .foregroundStyle(neonBlue)
                Text(search.isEmpty
                     ? "Hələ şəxsi söhbətin yoxdur"
                     : "Nəticə tapılmadı")
                    .font(.headline)
                Text("Söhbətlər burada görünəcək.")
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(Array(filtered.enumerated()), id: \.offset) { _, item in
                            Button {
                                selectedUser = item
                            } label: {
                                chatRow(item)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .refreshable { await loadChats() }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(background)
        .task {
            await loadChats()
            openDirectChatIfNeeded()
        }
        .onChange(of: directChatUserID) { _ in
            openDirectChatIfNeeded()
        }
        .sheet(item: Binding(
            get: {
                selectedUser.map { ChatSelection(user: $0) }
            },
            set: { selectedUser = $0?.user }
        )) { selection in
            PrivateChatDetailView(
                user: selection.user,
                currentUser: currentUser,
                background: background,
                panel: panel,
                neonBlue: neonBlue
            )
            .preferredColorScheme(.dark)
        }
    }

    @MainActor
    private func openDirectChatIfNeeded() {
        guard directChatUserID > 0 else { return }

        Task {
            do {
                let profile = try await R2TAPI.userProfile(directChatUserID)
                await MainActor.run {
                    var user = profile
                    user["id"] = directChatUserID
                    user["user_id"] = directChatUserID
                    selectedUser = user
                }
            } catch let fetchError {
                await MainActor.run {
                    self.error = fetchError.localizedDescription
                }
            }
        }
    }

    private func chatRow(_ item: [String: Any]) -> some View {
        let name = (item["name"] as? String)
            ?? (item["username"] as? String) ?? "İstifadəçi"
        let username = item["username"] as? String ?? ""
        let last = (item["lastMessage"] as? String)
            ?? (item["last_message"] as? String)
            ?? (item["message"] as? String) ?? ""

        let avatar = (item["avatar"] as? String)
            ?? (item["avatar_url"] as? String)
            ?? (item["profile_image"] as? String)
            ?? (item["profileImage"] as? String)
            ?? (item["photo"] as? String)

        return HStack(spacing: 12) {
            profileImageURL(avatar)
                .frame(width: 48, height: 48)
                .clipShape(Circle())
                .overlay(Circle().stroke(neonBlue.opacity(0.35), lineWidth: 1))

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 5) {
                    Text(name)
                        .font(.system(size: 15, weight: .semibold))
                        .lineLimit(1)

                    if item["verified"] as? Bool == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(neonBlue)
                    }
                }

                HStack(spacing: 5) {
                    if item["is_developer"] as? Bool == true {
                        profileBadge("DEVELOPER", color: .red)
                    }
                    if item["is_fans"] as? Bool == true {
                        profileBadge("FANS", color: Color(red: 1, green: 0.29, blue: 0.51))
                    }
                }

                if !username.isEmpty {
                    Text("@\(username)")
                        .font(.caption)
                        .foregroundStyle(neonBlue)
                }
                if !last.isEmpty {
                    Text(last)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                        .lineLimit(1)
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.white.opacity(0.4))
        }
        .padding(12)
        .background(panel)
        .clipShape(RoundedRectangle(cornerRadius: 15))
    }

    @MainActor
    private func loadChats() async {
        guard !loading else { return }
        loading = true
        defer { loading = false }
        do {
            conversations = try await R2TAPI.privateConversations()
            error = ""
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct ChatSelection: Identifiable {
    let user: [String: Any]
    var id: Int {
        (user["user_id"] as? Int)
            ?? (user["other_user_id"] as? Int)
            ?? (user["id"] as? Int) ?? 0
    }
}

private struct PrivateChatDetailView: View {

    private func profileBadge(_ title: String, color: Color) -> some View {
        Text(title)
            .font(.system(size: 9, weight: .heavy))
            .foregroundStyle(.white)
            .padding(.horizontal, 7)
            .padding(.vertical, 4)
            .background(color)
            .clipShape(RoundedRectangle(cornerRadius: 5))
    }


    let user: [String: Any]
    let currentUser: [String: Any]
    let background: Color
    let panel: Color
    let neonBlue: Color

    @Environment(\.dismiss) private var dismiss
    @State private var messages: [[String: Any]] = []
    @State private var text = ""
    @State private var loading = false
    @State private var sending = false
    @State private var error = ""

    private var userId: Int {
        (user["user_id"] as? Int)
            ?? (user["other_user_id"] as? Int)
            ?? (user["id"] as? Int) ?? 0
    }

    private var userName: String {
        (user["name"] as? String)
            ?? (user["username"] as? String) ?? "İstifadəçi"
    }

    private var userAvatar: String? {
        for key in ["avatar", "avatar_url", "profile_image", "profileImage", "photo"] {
            if let value = user[key] as? String,
               !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return nil
    }

    private var messageContent: some View {
        Group {
            if loading && messages.isEmpty {
                VStack {
                    Spacer()
                    ProgressView("Mesajlar yüklənir...")
                    Spacer()
                }
            } else if messages.isEmpty {
                VStack {
                    Spacer()
                    Image(systemName: "bubble.left.and.bubble.right.fill")
                        .font(.system(size: 38))
                        .foregroundStyle(neonBlue)
                    Text("Söhbətə salamla başla!")
                        .font(.headline)
                        .padding(.top, 8)
                    Spacer()
                }
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(messages.indices, id: \.self) { index in
                                messageBubble(messages[index])
                                    .id(index)
                            }
                        }
                        .padding(12)
                    }
                    .onChange(of: messages.count) { count in
                        if count > 0 {
                            withAnimation {
                                proxy.scrollTo(count - 1, anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }

    private var messageComposer: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Mesaj yaz...", text: $text, axis: .vertical)
                .lineLimit(1...5)
                .padding(12)
                .background(panel)
                .clipShape(RoundedRectangle(cornerRadius: 18))

            Button {
                Task { await send() }
            } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(neonBlue)
                    .clipShape(Circle())
            }
            .disabled(
                sending ||
                text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                userId <= 0
            )
        }
        .padding(12)
    }

    private var chatTitleView: some View {
        HStack(spacing: 8) {
            chatAvatar(userAvatar, size: 32)
                .overlay(
                    Circle().stroke(neonBlue.opacity(0.35), lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(userName)
                        .font(.headline)
                        .lineLimit(1)

                    if user["verified"] as? Bool == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(neonBlue)
                    }
                }

                HStack(spacing: 4) {
                    Text("Şəxsi çat")
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    if user["is_developer"] as? Bool == true {
                        profileBadge("DEVELOPER", color: .red)
                    }

                    if user["is_fans"] as? Bool == true {
                        profileBadge(
                            "FANS",
                            color: Color(red: 1, green: 0.29, blue: 0.51)
                        )
                    }
                }
            }
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !error.isEmpty {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .padding(8)
                }

                messageContent
                messageComposer
            }
            .background(background)
            .navigationTitle(userName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    chatTitleView
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("Bağla") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await loadMessages() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .task {
                await loadMessages()

                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)

                    if Task.isCancelled {
                        break
                    }

                    await loadMessages(silent: true)
                }
            }
        }
    }

    private func chatAvatar(_ path: String?, size: CGFloat) -> some View {
        Group {
            let value = (path ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let urlString: String? = {
                guard !value.isEmpty else { return nil }
                if value.hasPrefix("https://") || value.hasPrefix("http://") {
                    return value
                }
                return "https://api.r2t.lat" + (value.hasPrefix("/") ? value : "/" + value)
            }()

            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .scaledToFill()
                    } else {
                        avatarPlaceholder
                    }
                }
            } else {
                avatarPlaceholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
    }

    private var avatarPlaceholder: some View {
        Image(systemName: "person.crop.circle.fill")
            .resizable()
            .scaledToFill()
            .foregroundStyle(.white.opacity(0.8))
    }

    private func messageBubble(_ item: [String: Any]) -> some View {
        let senderId = (item["sender_id"] as? Int)
            ?? (item["user_id"] as? Int) ?? 0
        let myId = (currentUser["id"] as? Int)
            ?? (currentUser["user_id"] as? Int) ?? -1
        let mine = senderId == myId
        let content = (item["message"] as? String)
            ?? (item["content"] as? String) ?? ""
        let senderName = mine
            ? ((currentUser["name"] as? String)
                ?? (currentUser["username"] as? String) ?? "Mən")
            : ((item["sender_name"] as? String)
                ?? (item["name"] as? String)
                ?? (item["username"] as? String) ?? userName)
        let avatar = mine
            ? (currentUser["avatar"] as? String)
            : ((item["avatar"] as? String) ?? userAvatar)

        return HStack(alignment: .bottom, spacing: 8) {
            chatAvatar(avatar, size: 32)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(senderName)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    let senderProfile = mine ? currentUser : user

                    if senderProfile["verified"] as? Bool == true {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(neonBlue)
                    }
                    if senderProfile["is_developer"] as? Bool == true {
                        profileBadge("DEVELOPER", color: .red)
                    }
                    if senderProfile["is_fans"] as? Bool == true {
                        profileBadge("FANS", color: Color(red: 1, green: 0.29, blue: 0.51))
                    }
                }

                Text(content)
                    .font(.system(size: 15))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 10)
                    .background(mine ? neonBlue.opacity(0.85) : panel)
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .frame(maxWidth: 270, alignment: .leading)
            }
            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @MainActor
    private func loadMessages(silent: Bool = false) async {
        guard userId > 0 else {
            error = "İstifadəçi ID-si tapılmadı."
            return
        }
        if !silent { loading = true }
        defer { if !silent { loading = false } }

        do {
            let freshMessages = try await R2TAPI.privateMessages(userId)
            messages = freshMessages

            let myID = (currentUser["id"] as? Int)
                ?? (currentUser["id"] as? NSNumber)?.intValue
                ?? (currentUser["user_id"] as? Int)
                ?? (currentUser["user_id"] as? NSNumber)?.intValue
                ?? -1

            R2TNotificationManager.shared.observeMessages(
                freshMessages,
                conversationID: "private-\(myID)-\(userId)",
                currentUserID: myID,
                title: userName
            )

            error = ""
        } catch {
            if !silent {
                self.error = error.localizedDescription
            }
        }
    }

    @MainActor
    private func send() async {
        let value = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, !sending, userId > 0 else { return }
        guard value.count <= 2000 else {
            error = "Mesaj maksimum 2000 simvol ola bilər."
            return
        }

        sending = true
        defer { sending = false }

        do {
            let result = try await R2TAPI.sendPrivateMessage(
                receiverId: userId,
                message: value
            )
            text = ""
            if result["request"] as? Bool == true {
                error = "Mesaj istəyi göndərildi. Qarşı tərəf qəbul etdikdən sonra yazışa bilərsən."
            } else {
                error = ""
                await loadMessages()
            }
        } catch {
            self.error = error.localizedDescription
        }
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
