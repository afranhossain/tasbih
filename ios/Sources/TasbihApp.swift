import SwiftUI

@main
struct TasbihApp: App {
    var body: some Scene {
        WindowGroup {
            WebContainer()
                .ignoresSafeArea()
                .background(Color(red: 6 / 255, green: 26 / 255, blue: 24 / 255).ignoresSafeArea())
                .preferredColorScheme(.dark)
                .statusBarHidden(false)
        }
    }
}
