import SwiftUI

/// Connection form. Captures host/port/user/auth and connects over SSH.
struct ConnectionView: View {
  @Environment(AppModel.self) private var model

  var body: some View {
    @Bindable var model = model
    NavigationStack {
      Form {
        Section("Tailnet Host") {
          TextField("hostname or 100.x.y.z", text: $model.config.host)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .keyboardType(.URL)
          TextField("Username", text: $model.config.username)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          TextField("Port", value: $model.config.port, format: .number.grouping(.never))
            .keyboardType(.numberPad)
        }

        Section("Authentication") {
          Picker("Method", selection: $model.config.authKind) {
            Text("Password").tag(ConnectionConfig.AuthKind.password)
            Text("RSA Private Key").tag(ConnectionConfig.AuthKind.privateKeyRSA)
          }
          switch model.config.authKind {
          case .password:
            SecureField("Password", text: $model.secretInput)
              .textInputAutocapitalization(.never)
          case .privateKeyRSA:
            TextEditor(text: $model.secretInput)
              .frame(minHeight: 120)
              .font(.system(.footnote, design: .monospaced))
              .autocorrectionDisabled()
              .textInputAutocapitalization(.never)
            Text("Paste an unencrypted OpenSSH RSA private key (the contents of id_rsa).")
              .font(.caption)
              .foregroundStyle(.secondary)
          }
        }

        Section("Remote CLI") {
          TextField("supacode", text: $model.config.cliPath)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
          Toggle("Resolve via login shell (zsh -lc)", isOn: $model.config.useLoginShell)
          Text("Leave login shell on unless you set an absolute path to the supacode binary.")
            .font(.caption)
            .foregroundStyle(.secondary)
        }

        if case .failed(let message) = model.status {
          Section("Error") {
            Text(message)
              .foregroundStyle(.red)
              .font(.system(.footnote, design: .monospaced))
              .textSelection(.enabled)
          }
        }

        Section {
          Button {
            Task { await model.connect() }
          } label: {
            HStack {
              if model.status == .connecting {
                ProgressView()
                Text("Connecting…")
              } else {
                Text("Connect")
              }
            }
            .frame(maxWidth: .infinity)
          }
          .disabled(!model.config.isComplete || model.status == .connecting)
        }
      }
      .navigationTitle("Supacode Remote")
      // Persist on every edit so host/port/username/password are restored on the
      // next launch, even if the app is hard-killed before connecting.
      .onChange(of: model.config) { model.persist() }
      .onChange(of: model.secretInput) { model.persist() }
    }
  }
}
