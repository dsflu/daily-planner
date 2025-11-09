import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var apiKey = ""
    @State private var showAPIKey = false
    @State private var showDeleteConfirmation = false
    @State private var showSuccessMessage = false
    @State private var selectedModelId: String = "gpt-4o-mini"

    private let openAIService = OpenAIService.shared

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Settings")
                    .font(.system(size: 18, weight: .semibold))
                Spacer()
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 20))
                        .foregroundColor(.secondary)
                }
                .buttonStyle(.plain)
            }
            .padding()

            Divider()

            ScrollView {
                VStack(spacing: 20) {
                    // OpenAI Configuration Section
                    VStack(alignment: .leading, spacing: 12) {
                        Label {
                            Text("AI Configuration")
                                .font(.system(size: 15, weight: .semibold))
                        } icon: {
                            Image(systemName: "brain.head.profile")
                                .foregroundColor(.purple)
                        }

                        Text(
                            """
                            Configure OpenAI to get intelligent, \
                            AI-powered daily planning recommendations.
                            """
                        )
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)

                        if openAIService.hasAPIKey {
                            // Configuration Active
                            VStack(spacing: 12) {
                                HStack {
                                    Image(systemName: "checkmark.seal.fill")
                                        .foregroundColor(.green)
                                    Text("Configuration Active")
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundColor(.green)
                                    Spacer()
                                }
                                .padding(10)
                                .background(Color.green.opacity(0.1))
                                .cornerRadius(8)

                                // Model Selection
                                VStack(alignment: .leading, spacing: 6) {
                                    Text("AI Model")
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundColor(.secondary)

                                    Picker("Model", selection: $selectedModelId) {
                                        ForEach(
                                            OpenAIModel.availableModels,
                                            id: \.id
                                        ) { model in
                                            Text("\(model.name)")
                                                .tag(model.id)
                                        }
                                    }
                                    .pickerStyle(.menu)
                                    .labelsHidden()
                                    .onChange(of: selectedModelId) { newValue in
                                        _ = openAIService.saveSelectedModel(newValue)
                                    }
                                }
                                .padding(10)
                                .background(Color.secondary.opacity(0.05))
                                .cornerRadius(8)

                                // API Key Display
                                HStack {
                                    Text(
                                        showAPIKey
                                            ? (
                                                openAIService.getAPIKey() ?? ""
                                            )
                                            : "••••••••••••••••••••"
                                    )
                                    .font(.system(size: 11, design: .monospaced))
                                    .lineLimit(1)
                                    .truncationMode(.middle)

                                    Spacer()

                                    Button(action: {
                                        showAPIKey.toggle()
                                    }) {
                                        Image(
                                            systemName: showAPIKey
                                                ? "eye.slash" : "eye"
                                        )
                                        .font(.system(size: 11))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(10)
                                .background(Color.secondary.opacity(0.05))
                                .cornerRadius(8)

                                // Action Buttons
                                HStack(spacing: 10) {
                                    Button(action: {
                                        showDeleteConfirmation = true
                                    }) {
                                        Text("Delete Config")
                                            .font(.system(size: 12, weight: .medium))
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 8)
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.red)
                                }
                            }
                        } else {
                            // No Configuration
                            APIKeyInputView(
                                apiKey: $apiKey,
                                selectedModelId: $selectedModelId,
                                onSave: {
                                    if openAIService.saveAPIKey(apiKey) {
                                        _ = openAIService.saveSelectedModel(
                                            selectedModelId
                                        )
                                        showSuccessMessage = true
                                        apiKey = ""
                                    }
                                }
                            )
                        }
                    }
                    .padding()
                    .background(Color.secondary.opacity(0.03))
                    .cornerRadius(12)

                    // How to Get API Key
                    VStack(alignment: .leading, spacing: 10) {
                        Label {
                            Text("How to Get an API Key")
                                .font(.system(size: 13, weight: .semibold))
                        } icon: {
                            Image(systemName: "questionmark.circle")
                                .foregroundColor(.blue)
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            StepRow(step: "1", text: "Visit platform.openai.com")
                            StepRow(step: "2", text: "Sign up or log in")
                            StepRow(step: "3", text: "Go to API Keys section")
                            StepRow(step: "4", text: "Create new secret key")
                            StepRow(step: "5", text: "Copy and paste here")
                        }

                        Text(
                            """
                            Note: You'll need billing enabled. Cost is \
                            very low (~$0.01 per day's recommendations).
                            """
                        )
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                        .italic()
                    }
                    .padding()
                    .background(Color.blue.opacity(0.05))
                    .cornerRadius(12)

                    // App Info
                    VStack(spacing: 8) {
                        HStack {
                            Text("Daily Planner")
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            Text("v1.0.0")
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                    }
                    .padding()
                    .background(Color.secondary.opacity(0.03))
                    .cornerRadius(12)
                }
                .padding()
            }
        }
        .frame(width: 400, height: 600)
        .onAppear {
            selectedModelId = openAIService.getSelectedModel()
        }
        .alert(
            "Delete Configuration?",
            isPresented: $showDeleteConfirmation
        ) {
            Button("Delete", role: .destructive) {
                _ = openAIService.deleteAllConfiguration()
                selectedModelId = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(
                """
                This will remove your OpenAI API key and model selection, \
                disabling AI recommendations.
                """
            )
        }
        .alert("Success", isPresented: $showSuccessMessage) {
            Button("OK") {}
        } message: {
            Text("API Key saved successfully")
        }
    }
}

struct StepRow: View {
    let step: String
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Text(step)
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 16, height: 16)
                .background(Circle().fill(Color.blue))

            Text(text)
                .font(.system(size: 12))

            Spacer()
        }
    }
}

struct APIKeyInputView: View {
    @Binding var apiKey: String
    @Binding var selectedModelId: String
    let onSave: () -> Void

    @State private var showKey = false
    @State private var isValidKey = false

    var body: some View {
        VStack(spacing: 12) {
            // API Key Input
            VStack(alignment: .leading, spacing: 6) {
                Text("OpenAI API Key")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                HStack {
                    if showKey {
                        TextField("sk-...", text: $apiKey)
                            .font(.system(size: 11, design: .monospaced))
                            .textFieldStyle(.plain)
                    } else {
                        SecureField("sk-...", text: $apiKey)
                            .font(.system(size: 11, design: .monospaced))
                            .textFieldStyle(.plain)
                    }

                    Button(action: { showKey.toggle() }) {
                        Image(systemName: showKey ? "eye.slash" : "eye")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                }
                .padding(8)
                .background(Color.secondary.opacity(0.05))
                .cornerRadius(6)
                .onChange(of: apiKey) { newValue in
                    isValidKey = newValue.hasPrefix("sk-") && newValue.count > 20
                }
            }

            // Model Selection
            VStack(alignment: .leading, spacing: 6) {
                Text("Select AI Model")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                Picker("Model", selection: $selectedModelId) {
                    ForEach(OpenAIModel.availableModels, id: \.id) { model in
                        Text("\(model.name) - \(model.costEstimate)")
                            .tag(model.id)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
            }

            // Save Button
            Button(action: onSave) {
                Text("Save Configuration")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent)
            .disabled(!isValidKey)

            if !apiKey.isEmpty && !isValidKey {
                HStack {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundColor(.orange)
                    Text("API key should start with 'sk-'")
                        .font(.system(size: 10))
                }
            }
        }
    }
}
