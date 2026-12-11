import SwiftUI
import Cocoa

// For testing.
struct ColorizedTermiIconView: View {
    var body: some View {
        Image(nsImage: ColorizedTermiIcon(
            screenColors: [.purple, .blue],
            ghostColor: .yellow,
            frame: .aluminum
        ).makeImage(in: .main)!)
    }
}
