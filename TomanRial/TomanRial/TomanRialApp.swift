import SwiftUI
import UIKit

@main
struct TomanRialApp: App {
    init() {
        let bold = UIFont(name: "Vazirmatn-Bold", size: 16) ?? .boldSystemFont(ofSize: 16)
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: bold], for: .normal)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "fa_IR"))
                .preferredColorScheme(.dark)
        }
    }
}
