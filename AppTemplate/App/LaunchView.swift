import SwiftUI

struct LaunchView: View {
    @UIApplicationDelegateAdaptor(ReminderLink.self) private var link
    let launch: LaunchCoordinator

    var body: some View {
        let route = launch.route
        Group {
            switch route {
            case .loading:
                LoadingView()
            case .native:
                ContentView().environmentObject(link)
            case .web(let url):
                ZStack {
                    Color.black.ignoresSafeArea()
                    WebView(url: url, onAccept: launch.acceptPolicy, onFailure: launch.webLoadFailed)
                }
            case .webUnavailable(_, let failure):
                ContentUnavailableView {
                    Label(
                        failure == .offline ? "No Internet Connection" : "Privacy Policy Unavailable",
                        systemImage: failure == .offline ? "wifi.slash" : "doc.text"
                    )
                } description: {
                    Text("You need to accept the Privacy Policy to use the app. Check your connection and try again.")
                } actions: {
                    Button("Try Again", action: launch.retryWeb)
                        .buttonStyle(.borderedProminent)
                }
            case .invalidConfiguration:
                ContentUnavailableView(
                    "Privacy Policy Unavailable",
                    systemImage: "doc.text",
                    description: Text("The Privacy Policy link is invalid.")
                )
            }
        }
        .background {
            RouteWindowConfiguration(route: route)
                .frame(width: 0, height: 0)
                .allowsHitTesting(false)
        }
    }
}
