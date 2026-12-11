import SwiftUI

struct SettingsView: View {
    var body: some View {
        HStack {
            Image("AppIconImage")
                .resizable()
                .scaledToFit()
                .frame(width: 128, height: 128)

            VStack(alignment: .leading) {
                Label("Coming Soon.", systemImage: "wrench.and.screwdriver.fill")
                    .font(.title)
                    .symbolRenderingMode(.hierarchical)
                Text("You can't configure settings in the GUI yet. To modify settings, " +
                     "edit ~/Library/Application Support/com.faran52.termi/settings.json and reload the configuration.")
                .multilineTextAlignment(.leading)
                .lineLimit(nil)
            }
        }
        .padding()
        .frame(minWidth: 500, maxWidth: 500, minHeight: 156, maxHeight: 156)
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
