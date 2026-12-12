//
//  LoginSheet.swift
//  SyncFeature
//
//  Created by Vladimir Gusev on 27.03.2026.
//

package import SwiftUI
import Theme
import AnkiClients
import AnkiSync

package struct LoginSheet: View {
    @Environment(\.palette) private var palette

    @Binding var isPresented: Bool
    let onSuccess: () -> Void

    package init(isPresented: Binding<Bool>, onSuccess: @escaping () -> Void) {
        _isPresented = isPresented
        self.onSuccess = onSuccess
    }

    @State private var username = ""
    @State private var password = ""
    @State private var isLoading = false
    @State private var errorMessage: String?

    package var body: some View {
        NavigationStack {
            Form {
                Section {
                    // AnkiWeb signs in with the account's email address.
                    TextField("Email or Username", text: $username)
                        .textContentType(.username)
                        .keyboardType(.emailAddress)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                    SecureField("Password", text: $password)
                        .textContentType(.password)
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(palette.danger)
                            .amgiFont(.caption)
                    }
                }
                Section {
                    Button {
                        Task { await login() }
                    } label: {
                        if isLoading {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text("Sign In").frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(username.isEmpty || password.isEmpty || isLoading)
                }
            }
            .navigationTitle("Login")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { isPresented = false }
                }
            }
        }
    }

}

private extension LoginSheet {
    func login() async {
        isLoading = true
        errorMessage = nil
        do {
            _ = try await SyncClient.login(username: username, password: password)
            isPresented = false
            onSuccess()
        } catch {
            errorMessage = "Login failed. Check your username and password."
        }
        isLoading = false
    }
}

#if DEBUG

// MARK: - Preview

#Preview {
    LoginSheet(isPresented: .constant(true), onSuccess: {})
}
#endif
