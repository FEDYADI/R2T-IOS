    private var groupChatView: some View {
        NavigationView {
            VStack(spacing: 0) {
                if !activeGroupMembers.isEmpty {
                    DisclosureGroup("Üzvlər (\(activeGroupMembers.count))") {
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
                                        Text(role == "owner" ? "Qrup sahibi" :
                                             role == "admin" ? "Admin" : "Üzv")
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
                                        .contentShape(Circle())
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
                        .padding()
                    }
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
                    TextField("Mesaj yaz...", text: $groupChatText, axis: .vertical)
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
                    Button("Bağla") {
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
                                Text("\(activeGroupMembers.count) üzv")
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
                            Label("Qrup profili və üzvlər", systemImage: "person.3")
                        }

                        Button {
                            showGroupSettings = true
                        } label: {
                            Label("Qrup parametrləri", systemImage: "gearshape")
                        }

                        Button {
                            Task { await reloadGroupChat() }
                        } label: {
                            Label("Yenilə", systemImage: "arrow.clockwise")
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
        }
    }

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
                    Text("\(activeGroupMembers.count) üzv")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if (activeGroup?["role"] as? String) == "owner" {
                        PhotosPicker(
                            selection: $selectedGroupAvatarItem,
                            matching: .images
                        ) {
                            Label("Qrup şəklini dəyiş", systemImage: "camera")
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
                            Label("Dəvət linkini yenilə", systemImage: "arrow.clockwise")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .disabled(groupAvatarBusy || groupSettingsBusy)
                    }

                    if let link = activeGroup?["invite_link"] as? String,
                       !link.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Dəvət linki")
                                .font(.headline)
                            Text(link)
                                .font(.footnote)
                                .textSelection(.enabled)
                            Button {
                                UIPasteboard.general.string = link
                                groupProfileError = "Dəvət linki köçürüldü."
                            } label: {
                                Label("Linki köçür", systemImage: "doc.on.doc")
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
                        Text("Üzvlər")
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
                                        case "owner": return "Qrup sahibi"
                                        case "admin": return "Admin"
                                        default: return "Üzv"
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
                                                Label("Admin et", systemImage: "person.badge.key")
                                            }
                                        }

                                        if myRole == "owner" ||
                                            (myRole == "admin" && memberRole == "member") {
                                            Button(role: .destructive) {
                                                pendingGroupMemberId = memberId
                                                pendingGroupMemberName =
                                                    member["name"] as? String
                                                    ?? member["username"] as? String
                                                    ?? "bu üzv"
                                                showRemoveGroupMemberConfirmation = true
                                            } label: {
                                                Label("Qrupdan çıxar", systemImage: "person.crop.circle.badge.minus")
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
                            Label("Qrupu sil", systemImage: "trash")
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .disabled(groupDestructiveActionBusy)
                    } else {
                        Button(role: .destructive) {
                            showLeaveGroupConfirmation = true
                        } label: {
                            Label("Qrupdan çıx", systemImage: "rectangle.portrait.and.arrow.right")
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
            .navigationTitle("Qrup profili")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Bağla") { showGroupProfile = false }
                }
            }
            .alert("Üzvü qrupdan çıxar?", isPresented: $showRemoveGroupMemberConfirmation) {
                Button("Ləğv et", role: .cancel) {
                    pendingGroupMemberId = nil
                }
                Button("Çıxar", role: .destructive) {
                    if let id = pendingGroupMemberId {
                        Task { await removeActiveGroupMember(id) }
                    }
                }
            } message: {
                Text("\(pendingGroupMemberName) qrupdan çıxarılacaq.")
            }
            .alert("Qrupdan çıxmaq istəyirsən?", isPresented: $showLeaveGroupConfirmation) {
                Button("Ləğv et", role: .cancel) {}
                Button("Qrupdan çıx", role: .destructive) {
                    Task { await leaveActiveGroup() }
                }
            } message: {
                Text("Bu qrupun üzvlüyündən çıxacaqsan.")
            }
            .alert("Qrupu silmək istəyirsən?", isPresented: $showDeleteGroupConfirmation) {
                Button("Ləğv et", role: .cancel) {}
                Button("Qrupu sil", role: .destructive) {
                    Task { await deleteActiveGroup() }
                }
            } message: {
                Text("Qrup və onun mesajları silinə bilər. Bu əməliyyat geri qaytarılmaya bilər.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private var groupSettingsSheet: some View {
        NavigationView {
            Form {
                Section("Qrup məlumatları") {
                    TextField("Qrupun adı", text: $groupSettingsName)
                        .disabled((activeGroup?["role"] as? String) != "owner")

                    Toggle(
                        "Üzvlər mesaj yaza bilsin",
                        isOn: $groupSettingsMessagesEnabled
                    )
                    .disabled((activeGroup?["role"] as? String) != "owner")

                    Picker("Zəng icazəsi", selection: $groupSettingsCallPermission) {
                        Text("Hamı").tag("everyone")
                        Text("Yalnız adminlər").tag("admins")
                        Text("Bağlı").tag("disabled")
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
                                Text("Parametrləri yadda saxla")
                                    .fontWeight(.bold)
                            }
                            Spacer()
                        }
                    }
                    .disabled(groupSettingsBusy)
                }
            }
            .navigationTitle("Qrup parametrləri")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Ləğv et") { showGroupSettings = false }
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
