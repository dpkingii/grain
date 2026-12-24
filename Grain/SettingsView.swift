import KeyboardShortcuts
import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let model: TimerModel
    @AppStorage(Preferences.idleLimitKey) private var idleLimit = Preferences.defaultIdleLimit
    @AppStorage(Preferences.viewStyleKey) private var viewStyle = ViewStyle.glass
    @AppStorage(Preferences.dotColorKey) private var dotColor = DotColor.orange
    @AppStorage(Preferences.totalsKey) private var totalsDisplay = TotalsDisplay.today
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?
    @State private var newSubject = ""
    @State private var needsFocusCleared = false

    var body: some View {
        Form {
            Section("View") {
                HStack(alignment: .bottom, spacing: 0) {
                    ForEach(ViewStyle.allCases, id: \.self) { style in
                        ViewStyleOption(style: style, isSelected: viewStyle == style) { viewStyle = style }
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.vertical, 6)
            }

            Section {
                KeyboardShortcuts.Recorder("Start or pause", name: .toggleTimer)
                Stepper("Pause after \(idleLimit) min without input", value: $idleLimit, in: 1...60)
                if viewStyle != .classic {
                    Picker("Total below timer", selection: $totalsDisplay) {
                        ForEach(TotalsDisplay.allCases, id: \.self) { Text($0.rawValue) }
                    }
                }
                HStack(spacing: 10) {
                    Text("Dot color")
                    Spacer()
                    ForEach(DotColor.presets, id: \.self) { color in
                        DotColorOption(color: color, isSelected: dotColor == color) { dotColor = color }
                    }
                    ColorPicker("Custom dot color", selection: Binding(
                        get: { Color(nsColor: dotColor.nsColor) },
                        set: { dotColor = DotColor(custom: NSColor($0)) }
                    ), supportsOpacity: false)
                    .labelsHidden()
                    .help("Custom color")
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
        .frame(width: 420, height: 640)
        .onAppear {
            launchAtLogin = SMAppService.mainApp.status == .enabled
            needsFocusCleared = true
            clearInitialFocus()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            clearInitialFocus()
        }
    }

    // macOS focuses the first text field on open, so stray typing would rename a subject.
    // The window may not be key yet when the view appears, so this also runs once it is.
    private func clearInitialFocus() {
        DispatchQueue.main.async {
            guard needsFocusCleared, let window = NSApp.keyWindow, window.title == "Grain Settings" else { return }
            window.makeFirstResponder(nil)
            needsFocusCleared = false
        }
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

private struct ViewStyleOption: View {
    let style: ViewStyle
    let isSelected: Bool
    let select: () -> Void

    private var thumbnailWidth: CGFloat {
        switch style {
        case .glass: 96
        case .classic: 104
        case .compact: 108
        }
    }

    var body: some View {
        Button(action: select) {
            VStack(spacing: 8) {
                Image("View\(style.rawValue)")
                    .resizable()
                    .scaledToFit()
                    .frame(width: thumbnailWidth)
                    .padding(3)
                    .overlay {
                        RoundedRectangle(cornerRadius: 10)
                            .strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2.5)
                    }
                Text(style.rawValue)
                    .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct DotColorOption: View {
    let color: DotColor
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            Circle()
                .fill(Color(nsColor: color.nsColor))
                .frame(width: 16, height: 16)
                .overlay {
                    if isSelected { Circle().fill(.black.opacity(0.65)).frame(width: 6, height: 6) }
                }
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help(color.rawValue)
        .accessibilityLabel(color.rawValue)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
