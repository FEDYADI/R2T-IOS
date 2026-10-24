import SwiftUI

struct ContentView: View {
    @State private var email = ""
    @State private var password = ""
    @State private var showPassword = false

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
        ZStack {
            background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(spacing: 10) {
                        Text("✦")
                            .font(.system(size: 30, weight: .bold))
                            .foregroundStyle(neonBlue)

                        Text("R²T")
                            .font(.system(size: 42, weight: .bold))
                            .foregroundStyle(.white)

                        Text("Sosial dünya səninlə")
                            .font(.system(size: 15))
                            .foregroundStyle(
                                Color(red: 165 / 255,
                                      green: 183 / 255,
                                      blue: 215 / 255)
                            )

                        Text("Hər kəslə əlaqə qur! 💙")
                            .font(.subheadline)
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
                        Text("E-POÇT")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.8))

                        TextField("E-poçt ünvanın", text: $email)
                            .keyboardType(.emailAddress)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .padding(16)
                            .background(.white.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 14))
                            .overlay {
                                RoundedRectangle(cornerRadius: 14)
                                    .stroke(neonBlue.opacity(0.45))
                            }

                        Text("ŞİFRƏ")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.top, 8)

                        Group {
                            if showPassword {
                                TextField("Şifrən", text: $password)
                            } else {
                                SecureField("Şifrən", text: $password)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .padding(16)
                        .background(.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                        .overlay {
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(neonBlue.opacity(0.45))
                        }

                        Toggle("Şifrəni göstər", isOn: $showPassword)
                            .font(.footnote)
                            .tint(neonBlue)
                            .foregroundStyle(.white.opacity(0.8))
                    }

                    Button(action: {}) {
                        Text("DAXİL OL")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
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

                    Button(action: {}) {
                        Text("Hesabın yoxdur? Qeydiyyatdan keç")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(neonBlue)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.top, 4)
                }
                .padding(22)
            }
        }
        .preferredColorScheme(.dark)
    }
}

#Preview {
    ContentView()
}
