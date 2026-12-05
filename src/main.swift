// Portapapeles — historial del portapapeles en la barra de menú.
// Ctrl + P abre una ventana flotante tipo Spotlight; elegir un elemento lo deja listo para Cmd + V.

import AppKit
import Carbon
import ServiceManagement
import SwiftUI

// MARK: - Datos

struct ClipItem: Codable, Equatable {
    let text: String
    let date: Date
}

final class History {
    private(set) var items: [ClipItem] = []
    private let maxItems = 50
    private let fileURL: URL

    init() {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Portapapeles", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("history.json")
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? JSONDecoder().decode([ClipItem].self, from: data) {
            items = saved
        }
    }

    func add(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        items.removeAll { $0.text == text }
        items.insert(ClipItem(text: text, date: Date()), at: 0)
        if items.count > maxItems { items.removeLast(items.count - maxItems) }
        save()
    }

    func remove(_ text: String) {
        items.removeAll { $0.text == text }
        save()
    }

    func clear() {
        items.removeAll()
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - Modelo de la ventana

final class PanelModel: ObservableObject {
    @Published var items: [ClipItem]
    @Published var query = "" { didSet { selected = 0 } }
    @Published var selected = 0

    var onPick: (String) -> Void = { _ in }
    var onDelete: (String) -> Void = { _ in }

    init(items: [ClipItem]) {
        self.items = items
    }

    var filtered: [ClipItem] {
        let q = query.trimmingCharacters(in: .whitespaces)
        return q.isEmpty ? items : items.filter { $0.text.localizedCaseInsensitiveContains(q) }
    }

    func move(_ delta: Int) {
        let count = filtered.count
        guard count > 0 else { return }
        selected = min(max(selected + delta, 0), count - 1)
    }

    func pick(_ index: Int? = nil) {
        let list = filtered
        let i = index ?? selected
        guard list.indices.contains(i) else { return }
        onPick(list[i].text)
    }

    func deleteSelected() {
        let list = filtered
        guard list.indices.contains(selected) else { return }
        let text = list[selected].text
        onDelete(text)
        items.removeAll { $0.text == text }
        selected = min(selected, max(filtered.count - 1, 0))
    }
}

// MARK: - Vistas

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct Keycap: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4, style: .continuous).fill(Color.primary.opacity(0.08)))
    }
}

enum ClipKind {
    case link, email, number, multiline, text

    init(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.range(of: #"^https?://\S+$"#, options: .regularExpression) != nil {
            self = .link
        } else if t.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil {
            self = .email
        } else if t.range(of: #"^[-+]?[\d.,\s]*\d[\d.,\s]*[%€$]?$"#, options: .regularExpression) != nil {
            self = .number
        } else if t.contains("\n") {
            self = .multiline
        } else {
            self = .text
        }
    }

    var icon: String {
        switch self {
        case .link: return "link"
        case .email: return "envelope"
        case .number: return "number"
        case .multiline: return "text.alignleft"
        case .text: return "text.quote"
        }
    }

    var label: String {
        switch self {
        case .link: return "Enlace"
        case .email: return "Email"
        case .number: return "Número"
        case .multiline: return "Texto"
        case .text: return "Texto"
        }
    }
}

struct ClipRow: View {
    let item: ClipItem
    let index: Int
    let isSelected: Bool

    private static let relative: RelativeDateTimeFormatter = {
        let f = RelativeDateTimeFormatter()
        f.locale = Locale(identifier: "es_ES")
        f.unitsStyle = .short
        return f
    }()

    private var preview: String {
        item.text
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
    }

    private var subtitle: String {
        let kind = ClipKind(item.text)
        let lines = item.text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }.count
        let detail = lines > 1 ? "\(lines) líneas" : kind.label
        let when = Self.relative.localizedString(for: item.date, relativeTo: Date())
        return "\(when) · \(detail)"
    }

    var body: some View {
        let kind = ClipKind(item.text)
        HStack(spacing: 12) {
            Image(systemName: kind.icon)
                .font(.system(size: 13, weight: .medium))
                .frame(width: 30, height: 30)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(isSelected ? Color.white.opacity(0.22) : Color.primary.opacity(0.06))
                )
                .foregroundStyle(isSelected ? Color.white : Color.secondary)

            VStack(alignment: .leading, spacing: 3) {
                Text(preview)
                    .font(.system(size: 13.5))
                    .lineLimit(2)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.75) : Color.secondary)
            }

            Spacer(minLength: 8)

            if index < 9 {
                Text("⌘\(index + 1)")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary.opacity(0.7))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .contentShape(Rectangle())
    }
}

struct ClipboardView: View {
    @ObservedObject var model: PanelModel
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.secondary)
                TextField("Buscar en el portapapeles", text: $model.query)
                    .textFieldStyle(.plain)
                    .font(.system(size: 19))
                    .focused($searchFocused)
            }
            .padding(.horizontal, 18)
            .frame(height: 56)

            Divider().opacity(0.6)

            let list = model.filtered
            if list.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: model.query.isEmpty ? "doc.on.clipboard" : "magnifyingglass")
                        .font(.system(size: 30, weight: .light))
                        .foregroundStyle(.tertiary)
                    Text(model.query.isEmpty ? "Aún no has copiado nada" : "Sin resultados para “\(model.query)”")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(Array(list.enumerated()), id: \.offset) { index, item in
                                ClipRow(item: item, index: index, isSelected: index == model.selected)
                                    .id(index)
                                    .onTapGesture { model.pick(index) }
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: model.selected) { _, newValue in
                        withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(newValue) }
                    }
                }
            }

            Divider().opacity(0.6)

            HStack(spacing: 14) {
                HStack(spacing: 5) { Keycap(label: "↑↓"); Text("navegar") }
                HStack(spacing: 5) { Keycap(label: "↩"); Text("copiar") }
                HStack(spacing: 5) { Keycap(label: "⌘⌫"); Text("borrar") }
                HStack(spacing: 5) { Keycap(label: "esc"); Text("cerrar") }
                Spacer()
                Text("\(model.items.count) en el historial")
            }
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 16)
            .frame(height: 36)
        }
        .frame(width: 620, height: 460)
        .background(VisualEffect())
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .onAppear { searchFocused = true }
    }
}

struct ToastView: View {
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.green)
            Text("Copiado · pega con ⌘V")
                .font(.system(size: 13, weight: .medium))
        }
        .padding(.horizontal, 18)
        .frame(height: 40)
        .background(VisualEffect(material: .hudWindow))
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
    }
}

// MARK: - Ventanas

final class KeyPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

func makeFloatingPanel(size: NSSize, interactive: Bool) -> KeyPanel {
    let panel = KeyPanel(contentRect: NSRect(origin: .zero, size: size),
                         styleMask: [.borderless, .nonactivatingPanel],
                         backing: .buffered, defer: false)
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.level = .popUpMenu
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
    panel.ignoresMouseEvents = !interactive
    panel.isReleasedWhenClosed = false
    return panel
}

func screenWithMouse() -> NSScreen {
    let mouse = NSEvent.mouseLocation
    return NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, NSWindowDelegate {
    static var shared: AppDelegate?

    private let history = History()
    private let pasteboard = NSPasteboard.general
    private var lastChangeCount = 0
    private var statusItem: NSStatusItem!
    private var hotKeyRef: EventHotKeyRef?

    private var panel: KeyPanel?
    private var model: PanelModel?
    private var keyMonitor: Any?
    private var toast: KeyPanel?
    private var toastWork: DispatchWorkItem?

    // Gestores de contraseñas marcan así lo que copian: no lo guardamos.
    private let ignoredTypes: Set<String> = [
        "org.nspasteboard.ConcealedType",
        "org.nspasteboard.TransientType",
        "org.nspasteboard.AutoGeneratedType",
        "com.agilebits.onepassword",
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.button?.image = NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: "Portapapeles")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        lastChangeCount = pasteboard.changeCount
        Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.pollPasteboard()
        }

        registerHotKey()
    }

    // MARK: Portapapeles

    private func pollPasteboard() {
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        let types = Set((pasteboard.types ?? []).map(\.rawValue))
        guard types.isDisjoint(with: ignoredTypes) else { return }
        if let text = pasteboard.string(forType: .string) {
            history.add(text)
        }
    }

    private func copy(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        hidePanel()
        showToast()
    }

    // MARK: Ventana principal

    @objc func togglePanel() {
        if panel?.isVisible == true {
            hidePanel()
        } else {
            showPanel()
        }
    }

    private func showPanel() {
        let model = PanelModel(items: history.items)
        model.onPick = { [weak self] text in self?.copy(text) }
        model.onDelete = { [weak self] text in self?.history.remove(text) }
        self.model = model

        let size = NSSize(width: 620, height: 460)
        let panel = self.panel ?? makeFloatingPanel(size: size, interactive: true)
        panel.delegate = self
        panel.contentView = NSHostingView(rootView: ClipboardView(model: model))

        let frame = screenWithMouse().visibleFrame
        panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2,
                                     y: frame.maxY - frame.height * 0.18 - size.height))
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        panel.invalidateShadow()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 1
        }
        self.panel = panel

        if keyMonitor == nil {
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                self?.handleKey(event) ?? event
            }
        }
    }

    private func hidePanel() {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
            keyMonitor = nil
        }
        panel?.orderOut(nil)
        model = nil
    }

    private func handleKey(_ event: NSEvent) -> NSEvent? {
        guard let panel, panel.isKeyWindow, let model else { return event }
        let cmd = event.modifierFlags.contains(.command)

        switch event.keyCode {
        case 53: hidePanel(); return nil                      // esc
        case 126: model.move(-1); return nil                  // ↑
        case 125: model.move(1); return nil                   // ↓
        case 36, 76: model.pick(); return nil                 // ↩
        case 51 where cmd: model.deleteSelected(); return nil // ⌘⌫
        default: break
        }

        if cmd, let chars = event.charactersIgnoringModifiers, let n = Int(chars), (1...9).contains(n) {
            model.pick(n - 1)
            return nil
        }
        return event
    }

    func windowDidResignKey(_ notification: Notification) {
        if (notification.object as? NSWindow) === panel {
            hidePanel()
        }
    }

    // MARK: Aviso "Copiado"

    private func showToast() {
        let size = NSSize(width: 230, height: 40)
        let toast = self.toast ?? makeFloatingPanel(size: size, interactive: false)
        toast.contentView = NSHostingView(rootView: ToastView())
        let fitting = toast.contentView?.fittingSize ?? size
        let frame = screenWithMouse().visibleFrame
        toast.setFrame(NSRect(x: frame.midX - fitting.width / 2, y: frame.minY + 110,
                              width: fitting.width, height: fitting.height), display: true)
        toast.alphaValue = 1
        toast.orderFrontRegardless()
        toast.invalidateShadow()
        self.toast = toast

        toastWork?.cancel()
        let work = DispatchWorkItem { [weak toast] in
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.3
                toast?.animator().alphaValue = 0
            }, completionHandler: { toast?.orderOut(nil) })
        }
        toastWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1, execute: work)
    }

    // MARK: Menú de la barra

    @objc private func clearHistory() {
        history.clear()
    }

    @objc private func toggleLoginItem() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "No se pudo cambiar el inicio automático"
            alert.informativeText = error.localizedDescription
            alert.runModal()
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let open = NSMenuItem(title: "Abrir historial", action: #selector(togglePanel), keyEquivalent: "p")
        open.keyEquivalentModifierMask = [.control]
        open.target = self
        menu.addItem(open)

        menu.addItem(.separator())

        let clear = NSMenuItem(title: "Borrar historial", action: #selector(clearHistory), keyEquivalent: "")
        clear.target = self
        clear.isEnabled = !history.items.isEmpty
        menu.addItem(clear)

        let login = NSMenuItem(title: "Abrir al iniciar sesión", action: #selector(toggleLoginItem), keyEquivalent: "")
        login.target = self
        login.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(login)

        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: "Salir", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    // MARK: Atajo global (Ctrl + P)

    private func registerHotKey() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { AppDelegate.shared?.togglePanel() }
            return noErr
        }, 1, &eventType, nil, nil)

        let hotKeyID = EventHotKeyID(signature: OSType(0x50525450), id: 1) // "PRTP"
        RegisterEventHotKey(UInt32(kVK_ANSI_P), UInt32(controlKey), hotKeyID,
                            GetApplicationEventTarget(), 0, &hotKeyRef)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
