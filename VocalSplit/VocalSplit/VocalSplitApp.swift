import AVFoundation
import SwiftUI
import UIKit

@main
struct VocalSplitApp: App {
    @StateObject private var model = SplitViewModel()
    @StateObject private var player = StemPlayer()

    init() {
        let bold = UIFont(name: "Vazirmatn-Bold", size: 16) ?? .boldSystemFont(ofSize: 16)
        UIBarButtonItem.appearance().setTitleTextAttributes([.font: bold], for: .normal)
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(model)
                .environmentObject(player)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "fa_IR"))
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    model.importExternal(url: url)
                }
        }
    }
}
