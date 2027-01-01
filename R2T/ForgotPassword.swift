import SwiftUI

struct ForgotPasswordView: View {
    @Environment(\.dismiss) private var dismiss
    @State var email: String
    @State private var code = ""
    @State private var newPassword = ""
    @State private var codeSent = false
    @State private var busy = false
    @State private var message = ""

    private var lang: String {
        let l = String((Locale.preferredLanguages.first ?? "en").prefix(2))
        return ["az", "en", "ru", "tr"].contains(l) ? l : "en"
    }

    private func t(_ az: String, _ en: String, _ ru: String, _ tr: String) -> String {
        switch lang {
        case "az": return az
        case "ru": return ru
        case "tr": return tr
        default: return en
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("Email", text: $email)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .disabled(codeSent)

                if codeSent {
                    TextField(t("6 rəqəmli kod", "6-digit code", "Код из 6 цифр", "6 haneli kod"), text: $code)
                        .keyboardType(.numberPad)
                    SecureField(t("Yeni şifrə", "New password", "Новый пароль", "Yeni şifre"), text: $newPassword)
                }

                Button(codeSent
                       ? t("Şifrəni yenilə", "Reset password", "Сменить пароль", "Şifreyi yenile")
                       : t("Kod göndər", "Send code", "Отправить код", "Kod gönder")) {
                    Task { await submit() }
                }
                .disabled(busy || email.isEmpty)

                if !message.isEmpty { Text(message) }
            }
            .navigationTitle(t("Şifrənin bərpası", "Password reset", "Сброс пароля", "Şifre sıfırlama"))
            .toolbar {
                Button(t("Bağla", "Close", "Закрыть", "Kapat")) { dismiss() }
            }
        }
    }

    private func submit() async {
        let address = email.trimmingCharacters(in: .whitespacesAndNewlines)
        var body = ["email": address]
        var path = "api/auth/forgot-password/start"

        if codeSent {
            guard code.count == 6, code.allSatisfy({ $0.isNumber }),
                  newPassword.count >= 8, newPassword.utf8.count <= 72 else {
                message = t("Kod 6 rəqəm, şifrə ən azı 8 simvol olmalıdır.",
                            "Code must be 6 digits, password at least 8 characters.",
                            "Код из 6 цифр, пароль минимум 8 символов.",
                            "Kod 6 haneli, şifre en az 8 karakter olmalı.")
                return
            }
            path = "api/auth/forgot-password/reset"
            body["code"] = code
            body["newPassword"] = newPassword
        } else {
            body["language"] = lang
        }

        busy = true
        defer { busy = false }

        var request = URLRequest(url: R2TConfig.serverURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            let errorCode = json?["code"] as? String ?? ""

            if (200..<300).contains(status) {
                if codeSent {
                    message = t("Şifrə yeniləndi. İndi daxil ola bilərsən.",
                                "Password updated. You can sign in now.",
                                "Пароль обновлён. Теперь можно войти.",
                                "Şifre güncellendi. Artık giriş yapabilirsin.")
                } else {
                    codeSent = true
                    message = t("Email ünvanını yoxla.", "Check your email.",
                                "Проверьте почту.", "E-postanı kontrol et.")
                }
            } else if status == 429 {
                message = t("Çox cəhd etdin, bir az gözlə.", "Too many attempts, wait a bit.",
                            "Слишком много попыток, подождите.", "Çok fazla deneme, biraz bekle.")
            } else if errorCode == "INVALID_CODE" {
                message = t("Kod səhvdir.", "Wrong code.", "Неверный код.", "Kod yanlış.")
            } else if errorCode == "CODE_EXPIRED" {
                message = t("Kodun vaxtı bitib.", "The code has expired.",
                            "Срок кода истёк.", "Kodun süresi doldu.")
            } else {
                message = t("Alınmadı, yenidən yoxla.", "Something went wrong, try again.",
                            "Не получилось, повторите.", "Olmadı, tekrar dene.")
            }
        } catch {
            message = error.localizedDescription
        }
    }
}
