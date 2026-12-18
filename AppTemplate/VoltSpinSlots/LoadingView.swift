import SwiftUI

struct LoadingView: View {
    var body: some View {
        if let icon = UIImage(named: "NeonDreams") {
            ProgressView()
                .tint(.black)
                .controlSize(.extraLarge)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    Image(uiImage: icon)
                        .resizable()
                        .scaledToFill()
                        .overlay {
                            Rectangle()
                                .fill(.regularMaterial)
                                .opacity(0.4)
                        }
                        .ignoresSafeArea()
                }
        } else {
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

#Preview {
    LoadingView()
}
