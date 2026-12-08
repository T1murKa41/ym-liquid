import SwiftUI
import WebKit

struct LoginView: View {
    @Environment(AppModel.self) private var model
    @State private var showWeb = false
    @State private var showManual = false
    @State private var manualToken = ""
    @State private var busy = false

    var body: some View {
        ZStack {
            LiquidMesh().ignoresSafeArea()

            VStack(spacing: 22) {
                Image(systemName: "music.note")
                    .font(.system(size: 44, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 96, height: 96)
                    .glassEffect(.regular.tint(.orange.opacity(0.5)), in: .circle)

                VStack(spacing: 6) {
                    Text("YM Liquid").font(.system(size: 40, weight: .bold, design: .rounded))
                    Text("Неофициальный клиент Яндекс Музыки")
                        .foregroundStyle(.secondary)
                }

                Button { showWeb = true } label: {
                    Label("Войти через Яндекс ID", systemImage: "person.crop.circle.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.extraLarge)
                .disabled(busy)

                if showManual {
                    HStack {
                        SecureField("OAuth-токен", text: $manualToken)
                            .textFieldStyle(.plain)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .glassEffect(.regular, in: .capsule)
                            .onSubmit(submitManual)
                        Button("Войти", action: submitManual)
                            .buttonStyle(.glass)
                            .disabled(manualToken.isEmpty || busy)
                    }
                    .transition(.move(edge: .top).combined(with: .opacity))
                } else {
                    Button("У меня есть токен") { withAnimation(.spring) { showManual = true } }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                }

                if busy { ProgressView() }
                if let err = model.authError {
                    Text(err).font(.callout).foregroundStyle(.red).multilineTextAlignment(.center)
                }
            }
            .padding(40)
            .frame(width: 440)
            .glassEffect(.regular, in: .rect(cornerRadius: 40))
        }
        .sheet(isPresented: $showWeb) {
            VStack(spacing: 0) {
                HStack {
                    Text("Вход в Яндекс").font(.headline)
                    Spacer()
                    Button("Отмена") { showWeb = false }.keyboardShortcut(.cancelAction)
                }
                .padding(12)
                OAuthWebView { token in
                    showWeb = false
                    signIn(token)
                }
            }
            .frame(width: 520, height: 700)
        }
    }

    private func submitManual() { signIn(manualToken) }

    private func signIn(_ token: String) {
        busy = true
        Task {
            await model.signIn(token: token)
            busy = false
        }
    }
}

/// Shows the Yandex OAuth page and catches the `#access_token=` redirect.
struct OAuthWebView: NSViewRepresentable {
    let onToken: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onToken: onToken) }

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        context.coordinator.observation = web.observe(\.url, options: [.new]) { web, _ in
            Task { @MainActor in context.coordinator.check(web.url) }
        }
        web.load(URLRequest(url: YandexMusicAPI.oauthURL))
        return web
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {}

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate {
        let onToken: (String) -> Void
        var observation: NSKeyValueObservation?
        private var done = false

        init(onToken: @escaping (String) -> Void) { self.onToken = onToken }

        @discardableResult
        func check(_ url: URL?) -> Bool {
            guard !done, let fragment = url?.fragment, fragment.contains("access_token=") else { return false }
            var comps = URLComponents()
            comps.query = fragment
            guard let token = comps.queryItems?.first(where: { $0.name == "access_token" })?.value else { return false }
            done = true
            onToken(token)
            return true
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
            check(navigationAction.request.url) ? .cancel : .allow
        }
    }
}
