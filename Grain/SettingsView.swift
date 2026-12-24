import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let model: TimerModel
    @AppStorage(Preferences.idleLimitKey) private var idleLimit = Preferences.defaultIdleLimit
    @AppStorage(Preferences.viewStyleKey) private var viewStyle = ViewStyle.glass
    @AppStorage(Preferences.totalsKey) private var totalsDisplay = TotalsDisplay.today
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var newSubject = ""

    var body: some View {
        Form {
            Section {
                KeyboardShortcuts.Recorder("Start or pause", name: .toggleTimer)
                Stepper("Pause after \(idleLimit) min without input", value: $idleLimit, in: 1...60)
                Picker("View", selection: $viewStyle) {
                    ForEach(ViewStyle.allCases, id: \.self) { Text($0.rawValue) }
                }
                if viewStyle != .classic {
                    Picker("Total below timer", selection: $totalsDisplay) {
                        ForEach(TotalsDisplay.allCases, id: \.self) { Text($0.rawValue) }
                    }
                }
                Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: { setLaunchAtLogin($0) }))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.orange)
                }
            }

            Section("Subjects") {
                ForEach(model.activeSubjects) { SubjectRow(model: model, subject: $0) }
                HStack {
                    TextField("New subject", text: $newSubject, prompt: Text("New subject"))
                        .labelsHidden()
                        .onSubmit(add)
                    Button("Add", action: add)
                        .disabled(newSubject.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 400, height: 420)
        .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }
    }

    private func add() {
        if model.addSubject(newSubject) { newSubject = "" }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            loginError = SMAppService.mainApp.status == .requiresApproval
                ? "Allow Grain in System Settings > General > Login Items." : nil
        } catch {
            loginError = error.localizedDescription
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }
}

private struct SubjectRow: View {
    let model: TimerModel
    let subject: Subject
    @State private var name: String
    @FocusState private var focused: Bool

    init(model: TimerModel, subject: Subject) {
        self.model = model
        self.subject = subject
        _name = State(initialValue: subject.name)
    }

    var body: some View {
        HStack {
            TextField("Subject name", text: $name)
                .labelsHidden()
                .focused($focused)
                .onSubmit(rename)
                .onChange(of: focused) { if !focused { rename() } }
            Button("Archive") { model.archiveSubject(subject.id) }
                .disabled(!model.canArchive(subject.id))
                .help("Hides the subject and keeps its past time. Add the same name again to bring it back.")
        }
    }

    private func rename() {
        guard name != subject.name else { return }
        if !model.renameSubject(subject.id, to: name) { name = subject.name }
    }
}
