import SwiftUI

struct ContentView: View {
    var body: some View {
        ZStack {
            Color(red: 0.04, green: 0.07, blue: 0.14)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Text("R2T")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.blue)

                Text("Sosial dünya səninlə")
                    .font(.title3)
                    .foregroundStyle(.white)

                Text("Hər kəslə əlaqə qur! 💙")
                    .foregroundStyle(.white.opacity(0.75))
            }
        }
    }
}
