import SwiftUI

struct ContentView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var isLoading = false
    @State private var statusMessage = ""
    @State private var isLoggedIn = false
    @State private var currentUser: [String: Any] = [:]

    private let background = Color(
        red: 7 / 255,
        green: 12 / 255,
        blue: 30 / 255
    )

    private let neonBlue = Color(
        red: 70 / 255,
        green: 200 / 255,
        blue: 255 / 255
    )

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                background.ignoresSafeArea()

                if isLoggedIn {
                    homeView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    loginView
                        .frame(maxWidth: .infinity, minHeight: geometry.size.height, alignment: .top)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .preferredColorScheme(.dark)
    }

    private var loginView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(spacing: 10) {
                    Image("R2TLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 100, height: 100)
                        .accessibilityLabel("R2T loqosu")

                    Text("Sosial dünya səninlə")
                        .font(.system(size: 15))
                        .foregroundStyle(
                            Color(
                                red: 165 / 255,
                                green: 183 / 255,
                                blue: 215 / 255
                            )
                        )

                    Text("Hər kəslə əlaqə qur! 💙")
                        .foregroundStyle(.white.opacity(0.75))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 30)
                .background(.black.opacity(0.65))
                .clipShape(RoundedRectangle(cornerRadius: 28))
                .overlay {
                    RoundedRectangle(cornerRadius: 28)
                        .stroke(neonBlue.opacity(0.8), lineWidth: 1)
                }

                Text("Xoş gəlmisən!")
                    .font(.system(size: 27, weight: .bold))
                    .foregroundStyle(.white)

                Text("Hesabına daxil olmaq üçün məlumatlarını yaz.")
                    .font(.subheadline)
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
                        .font(.footnote)
                        .tint(neonBlue)
                        .foregroundStyle(.white.opacity(0.8))
                }

                Button {
                    Task {
                        await login()
                    }
                } label: {
                    HStack {
                        if isLoading {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("DAXİL OL")
                                .font(.system(size: 16, weight: .bold))
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 18)
                    .background(
                        LinearGradient(
                            colors: [
                                Color(red: 0, green: 0.35, blue: 0.8),
                                Color(red: 0.16, green: 0.08, blue: 0.5)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                    .overlay {
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(neonBlue.opacity(0.8), lineWidth: 1)
                    }
                }
                .foregroundStyle(.white)
                .disabled(isLoading)

                if !statusMessage.isEmpty {
                    Text(statusMessage)
                        .font(.system(size: 14))
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity)
                        .multilineTextAlignment(.center)
                }

                Text("Qeydiyyat növbəti mərhələdə əlavə ediləcək.")
                    .font(.system(size: 13))
                    .foregroundStyle(neonBlue)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
            .padding(22)
        }
    }

    private var homeView: some View {
        VStack(spacing: 18) {
            Image("R2TLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 100, height: 100)
                .accessibilityLabel("R2T loqosu")

            Text("Giriş uğurludur!")
                .font(.title2.bold())
                .foregroundStyle(.white)

            if let username = currentUser["username"] as? String {
                Text("@\(username)")
                    .foregroundStyle(.white.opacity(0.8))
            } else if let name = currentUser["name"] as? String {
                Text(name)
                    .foregroundStyle(.white.opacity(0.8))
            }

            Text("Ana səhifə növbəti mərhələdə hazırlanacaq.")
                .foregroundStyle(.white.opacity(0.7))
                .multilineTextAlignment(.center)

            Button("Çıxış") {
                R2TAPI.deleteToken()
                currentUser = [:]
                isLoggedIn = false
                statusMessage = ""
                password = ""
            }
            .foregroundStyle(neonBlue)
        }
        .padding(24)
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(.white.opacity(0.8))
    }

    @MainActor
    private func login() async {
        let cleanEmail = email.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !cleanEmail.isEmpty, !password.isEmpty else {
            statusMessage = "E-poçt və şifrəni daxil et."
            return
        }

        isLoading = true
        statusMessage = ""
        defer { isLoading = false }

        do {
            let result = try await R2TAPI.login(
                email: cleanEmail,
                password: password
            )

            guard let token = result["token"] as? String,
                  !token.isEmpty else {
                statusMessage = result["error"] as? String
                    ?? "Giriş tamamlanmadı. Hesabın təsdiqini yoxla."
                return
            }

            do {
                currentUser = try await R2TAPI.currentUser()
                isLoggedIn = true
            } catch {
                statusMessage = "Giriş tokeni alındı, amma profil yüklənmədi: \(error.localizedDescription)"
            }
        } catch {
            statusMessage = error.localizedDescription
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
