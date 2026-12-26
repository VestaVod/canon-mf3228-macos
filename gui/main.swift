// MF3228 Scan — small AppKit front-end for scan/mf3200scan.
// SPDX-License-Identifier: GPL-3.0-only

import AppKit

let isRussian = (Locale.preferredLanguages.first ?? "en")
    .lowercased()
    .hasPrefix("ru")

func L(_ en: String, _ ru: String) -> String {
    isRussian ? ru : en
}

func timestampString() -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
    return formatter.string(from: Date())
}

func abbreviate(_ url: URL) -> String {
    let home = NSHomeDirectory()
    let path = url.path
    if path == home { return "~" }
    if path.hasPrefix(home + "/") {
        return "~" + path.dropFirst(home.count)
    }
    return path
}

func findRepoRoot() -> URL? {
    let fm = FileManager.default
    var starts: [URL] = []
    if let saved = UserDefaults.standard.string(forKey: "ProjectRoot"),
       !saved.isEmpty {
        starts.append(URL(fileURLWithPath: saved, isDirectory: true))
    }
    starts.append(Bundle.main.bundleURL)
    starts.append(Bundle.main.bundleURL.deletingLastPathComponent())
    starts.append(URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true))

    for start in starts {
        var dir = start
        for _ in 0..<7 {
            let script = dir.appendingPathComponent("scan/mf3200scan")
            if fm.isExecutableFile(atPath: script.path) {
                return dir
            }
            let parent = dir.deletingLastPathComponent()
            if parent.path == dir.path { break }
            dir = parent
        }
    }
    return nil
}

func hasSaneBuild(_ root: URL) -> Bool {
    let scanimage = root.appendingPathComponent("scan/.sane/bin/scanimage")
    return FileManager.default.isExecutableFile(atPath: scanimage.path)
}

func scanArguments(script: String, mode: String, dpi: String,
                   format: String, output: String) -> [String] {
    [script, "--no-prompt", "--no-open",
     "--mode", mode, "--dpi", dpi,
     "--format", format, "--output", output,
     "--timeout", dpi == "600" ? "600" : "300"]
}

func scanEnvironment() -> [String: String] {
    var environment = ProcessInfo.processInfo.environment
    environment["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
    return environment
}

func cliError(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

// Headless scan, useful for scripts and for testing the same code path as
// the Scan button. Does not start the UI.
if CommandLine.arguments.contains("--scan") {
    func value(_ flag: String, default fallback: String) -> String {
        let args = CommandLine.arguments
        if let index = args.firstIndex(of: flag), index + 1 < args.count {
            return args[index + 1]
        }
        return fallback
    }

    guard let root = findRepoRoot() else {
        cliError("Project folder not found. Use --check or set ProjectRoot defaults.")
    }
    guard hasSaneBuild(root) else {
        cliError("SANE is not built. Run ./scan/build-sane.sh in \(root.path)")
    }

    let script = root.appendingPathComponent("scan/mf3200scan").path
    let mode = value("--mode", default: "Color")
    let dpi = value("--dpi", default: "300")
    let format = value("--format", default: "pdf")
    let output = value("--output", default:
        NSHomeDirectory() + "/Desktop/Scan " + timestampString() + "." + format)

    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/bin/bash")
    process.arguments = scanArguments(script: script, mode: mode, dpi: dpi,
                                      format: format, output: output)
    process.environment = scanEnvironment()
    do {
        try process.run()
    } catch {
        cliError("Could not start the scan: \(error.localizedDescription)")
    }
    process.waitUntilExit()
    exit(process.terminationStatus)
}

// Headless check used by the build script and CI.
if CommandLine.arguments.contains("--check") {
    if let root = findRepoRoot() {
        print("repo root: \(root.path)")
        print("scan script: ok")
        print("sane: \(hasSaneBuild(root) ? "ok" : "missing")")
        exit(0)
    }
    print("repo root: not found")
    exit(1)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow!
    private var modePopup: NSPopUpButton!
    private var dpiPopup: NSPopUpButton!
    private var formatPopup: NSPopUpButton!
    private var folderLabel: NSTextField!
    private var folderButton: NSButton!
    private var openCheckbox: NSButton!
    private var scanButton: NSButton!
    private var cancelButton: NSButton!
    private var revealButton: NSButton!
    private var spinner: NSProgressIndicator!
    private var statusLabel: NSTextField!

    private var repoRoot: URL?
    private var outputFolder: URL
    private var process: Process?
    private var lastOutput: URL?
    private var userCancelled = false
    private var elapsedTimer: Timer?
    private var scanStartTime: Date?
    private var scanMode = "Color"
    private var scanDPI = "300"
    private var scanPipe: Pipe?
    private var scanOutput: URL?
    private var finalizing = false

    override init() {
        let fm = FileManager.default
        if let saved = UserDefaults.standard.string(forKey: "OutputFolder"),
           fm.fileExists(atPath: saved) {
            outputFolder = URL(fileURLWithPath: saved, isDirectory: true)
        } else {
            outputFolder = fm.urls(for: .desktopDirectory, in: .userDomainMask).first
                ?? URL(fileURLWithPath: NSHomeDirectory(), isDirectory: true)
        }
        super.init()
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        buildMenu()
        buildWindow()
        window.center()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        refreshProject()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let process, process.isRunning {
            killScanimage()
            process.terminate()
        }
    }

    // MARK: - UI

    private func buildMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        let about = NSMenuItem(
            title: L("About MF3228 Scan", "О программе MF3228 Scan"),
            action: #selector(showAbout), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())
        let chooseProject = NSMenuItem(
            title: L("Choose Project Folder…", "Выбрать папку проекта…"),
            action: #selector(chooseProject), keyEquivalent: "o")
        chooseProject.target = self
        appMenu.addItem(chooseProject)
        appMenu.addItem(.separator())
        appMenu.addItem(
            withTitle: L("Quit MF3228 Scan", "Завершить MF3228 Scan"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q")
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: L("Edit", "Правка"))
        editMenu.addItem(
            withTitle: L("Copy", "Копировать"),
            action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(
            withTitle: L("Select All", "Выбрать всё"),
            action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu

        NSApp.mainMenu = mainMenu
    }

    private func buildWindow() {
        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 430),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false)
        window.title = "MF3228 Scan"
        window.isReleasedWhenClosed = false

        let content = NSView()
        window.contentView = content

        let instructions = NSTextField(wrappingLabelWithString: L(
            "1. Put the page on the scanner glass.\n" +
            "2. Press Scan on the printer panel.\n" +
            "3. Click Scan here.",
            "1. Положите лист на стекло сканера.\n" +
            "2. Нажмите Scan на панели принтера.\n" +
            "3. Нажмите «Сканировать»."))
        instructions.preferredMaxLayoutWidth = 500

        modePopup = NSPopUpButton()
        modePopup.addItems(withTitles: [
            L("Color", "Цвет"),
            L("Grayscale", "Оттенки серого"),
            L("Line art", "Ч/б (Line art)")
        ])

        dpiPopup = NSPopUpButton()
        dpiPopup.addItems(withTitles: ["75", "150", "300", "600"])
        dpiPopup.selectItem(withTitle: "300")

        formatPopup = NSPopUpButton()
        formatPopup.addItems(withTitles: ["PDF", "PNG", "TIFF", "JPEG"])

        for popup in [modePopup!, dpiPopup!, formatPopup!] {
            popup.widthAnchor.constraint(equalToConstant: 220).isActive = true
        }

        folderLabel = NSTextField(labelWithString: abbreviate(outputFolder))
        folderLabel.lineBreakMode = .byTruncatingMiddle
        folderLabel.toolTip = outputFolder.path
        folderLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        folderLabel.widthAnchor.constraint(equalToConstant: 160).isActive = true

        folderButton = NSButton(
            title: L("Choose…", "Выбрать…"),
            target: self, action: #selector(chooseOutputFolder))

        let folderRow = NSStackView(views: [folderLabel, folderButton])
        folderRow.orientation = .horizontal
        folderRow.spacing = 8

        let grid = NSGridView(views: [
            [formLabel(L("Mode", "Режим")), modePopup],
            [formLabel(L("Resolution", "Разрешение")), dpiPopup],
            [formLabel(L("Format", "Формат")), formatPopup],
            [formLabel(L("Folder", "Папка")), folderRow]
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.columnSpacing = 12
        grid.rowSpacing = 10

        openCheckbox = NSButton(
            checkboxWithTitle: L("Open after scanning", "Открыть после сканирования"),
            target: nil, action: nil)
        openCheckbox.state = .on

        scanButton = NSButton(
            title: L("Scan", "Сканировать"),
            target: self, action: #selector(startScan))
        scanButton.bezelStyle = .rounded
        scanButton.keyEquivalent = "\r"
        scanButton.widthAnchor.constraint(greaterThanOrEqualToConstant: 130).isActive = true

        cancelButton = NSButton(
            title: L("Cancel", "Отмена"),
            target: self, action: #selector(cancelScan))
        cancelButton.bezelStyle = .rounded
        cancelButton.isHidden = true

        revealButton = NSButton(
            title: L("Show in Finder", "Показать в Finder"),
            target: self, action: #selector(revealResult))
        revealButton.bezelStyle = .rounded
        revealButton.isHidden = true

        let buttons = NSStackView(views: [scanButton, cancelButton, revealButton])
        buttons.orientation = .horizontal
        buttons.spacing = 10

        spinner = NSProgressIndicator()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.widthAnchor.constraint(equalToConstant: 16).isActive = true
        spinner.heightAnchor.constraint(equalToConstant: 16).isActive = true

        statusLabel = NSTextField(wrappingLabelWithString: "")
        statusLabel.preferredMaxLayoutWidth = 470
        statusLabel.isSelectable = true
        statusLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let statusRow = NSStackView(views: [spinner, statusLabel])
        statusRow.orientation = .horizontal
        statusRow.alignment = .top
        statusRow.spacing = 8

        let stack = NSStackView(views: [
            instructions, grid, openCheckbox, buttons, statusRow
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)

        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 20),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -20),
            stack.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            stack.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -20)
        ])
    }

    private func formLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.alignment = .right
        return label
    }

    private func setStatus(_ text: String, color: NSColor) {
        statusLabel.stringValue = text
        statusLabel.textColor = color
    }

    // MARK: - Project handling

    private func refreshProject() {
        guard let root = findRepoRoot() else {
            repoRoot = nil
            scanButton.isEnabled = false
            setStatus(L(
                "Project folder not found. Use the application menu to choose it.",
                "Папка проекта не найдена. Выберите её в меню приложения."),
                color: .systemRed)
            return
        }
        repoRoot = root
        UserDefaults.standard.set(root.path, forKey: "ProjectRoot")
        scanButton.isEnabled = true
        if hasSaneBuild(root) {
            setStatus(L(
                "Ready. Put the page on the glass and press Scan on the printer.",
                "Готово. Положите лист на стекло и нажмите Scan на принтере."),
                color: .secondaryLabelColor)
        } else {
            setStatus(L(
                "SANE is not built yet. Run ./scan/build-sane.sh in the project folder.",
                "SANE ещё не собрана. Выполните ./scan/build-sane.sh в папке проекта."),
                color: .systemOrange)
        }
    }

    @objc private func chooseProject() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = L("Choose", "Выбрать")
        panel.message = L(
            "Select the canon-mf3200-macos folder (it contains scan/mf3200scan).",
            "Выберите папку canon-mf3200-macos (в ней есть scan/mf3200scan).")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let script = url.appendingPathComponent("scan/mf3200scan")
        guard FileManager.default.isExecutableFile(atPath: script.path) else {
            showAlert(
                title: L("Wrong folder", "Не та папка"),
                text: L("scan/mf3200scan was not found in the selected folder.",
                        "В выбранной папке нет scan/mf3200scan."))
            return
        }
        repoRoot = url
        UserDefaults.standard.set(url.path, forKey: "ProjectRoot")
        refreshProject()
    }

    @objc private func chooseOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = outputFolder
        panel.prompt = L("Choose", "Выбрать")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        outputFolder = url
        UserDefaults.standard.set(url.path, forKey: "OutputFolder")
        folderLabel.stringValue = abbreviate(url)
        folderLabel.toolTip = url.path
    }

    @objc private func showAbout() {
        NSApp.orderFrontStandardAboutPanel(nil)
    }

    // MARK: - Scanning

    @objc private func startScan() {
        guard let root = repoRoot else {
            chooseProject()
            return
        }
        let script = root.appendingPathComponent("scan/mf3200scan")
        guard FileManager.default.isExecutableFile(atPath: script.path) else {
            refreshProject()
            return
        }
        guard hasSaneBuild(root) else {
            showAlert(
                title: L("SANE is not built", "SANE не собрана"),
                text: L("Run this once in the project folder:\n\n./scan/build-sane.sh",
                        "Один раз выполните в папке проекта:\n\n./scan/build-sane.sh"))
            return
        }

        let modes = ["Color", "Gray", "Lineart"]
        let mode = modes[modePopup.indexOfSelectedItem]
        let dpi = dpiPopup.titleOfSelectedItem ?? "300"
        scanMode = mode
        scanDPI = dpi
        let format = (formatPopup.titleOfSelectedItem ?? "PDF").lowercased()
        let name = "Scan " + timestampString() + "." + format
        let output = outputFolder.appendingPathComponent(name)

        try? FileManager.default.createDirectory(
            at: outputFolder, withIntermediateDirectories: true)

        let args = scanArguments(script: script.path, mode: mode, dpi: dpi,
                                 format: format, output: output.path)

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = args
        process.environment = scanEnvironment()

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        userCancelled = false
        lastOutput = nil
        revealButton.isHidden = true
        setBusy(true)
        setStatus(L(
            "Scanning… Estimated data: ~\(estimatedMB()) MB. The first block can take up to 30 seconds.",
            "Сканирование… Объём данных: ~\(estimatedMB()) МБ. Первый блок может занять до 30 секунд."),
            color: .secondaryLabelColor)
        scanStartTime = Date()
        elapsedTimer?.invalidate()
        elapsedTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tickElapsed()
        }
        spinner.startAnimation(nil)

        do {
            try process.run()
        } catch {
            setBusy(false)
            spinner.stopAnimation(nil)
            setStatus(L("Could not start the scan.", "Не удалось запустить скан."),
                      color: .systemRed)
            showAlert(title: L("Scan failed", "Ошибка сканирования"),
                      text: error.localizedDescription)
            return
        }

        self.process = process
        self.scanPipe = pipe
        self.scanOutput = output
    }

    @objc private func cancelScan() {
        guard let process, process.isRunning else { return }
        userCancelled = true
        setStatus(L("Cancelling…", "Отмена…"), color: .secondaryLabelColor)
        killScanimage()
        process.terminate()
    }

    private func killScanimage() {
        let killer = Process()
        killer.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        killer.arguments = ["-TERM", "scanimage"]
        try? killer.run()
        killer.waitUntilExit()
    }

    private func finishScan(process: Process, output: URL, data: Data) {
        self.process = nil
        setBusy(false)
        spinner.stopAnimation(nil)

        let text = String(data: data, encoding: .utf8) ?? ""
        let success = process.terminationStatus == 0
            && FileManager.default.fileExists(atPath: output.path)

        if success {
            lastOutput = output
            revealButton.isHidden = false
            setStatus(L("Saved: \(abbreviate(output))",
                        "Сохранено: \(abbreviate(output))"),
                      color: .labelColor)
            if openCheckbox.state == .on {
                NSWorkspace.shared.open(output)
            }
            return
        }

        if FileManager.default.fileExists(atPath: output.path) {
            try? FileManager.default.removeItem(at: output)
        }

        if userCancelled {
            setStatus(L("Cancelled.", "Отменено."), color: .secondaryLabelColor)
            return
        }

        var hint: String
        if text.contains("Patched SANE is not built") {
            hint = L("Run ./scan/build-sane.sh in the project folder.",
                     "Выполните ./scan/build-sane.sh в папке проекта.")
        } else if text.contains("Scanner not found") {
            hint = L("Connect the printer by USB and press Scan on its panel.",
                     "Подключите принтер по USB и нажмите Scan на его панели.")
        } else if text.contains("EIO") || text.contains("Scan failed") {
            hint = L(
                "Press Scan on the printer panel again. If that does not help, " +
                "power the printer off and on.",
                "Нажмите Scan на панели принтера ещё раз. Если не поможет — " +
                "выключите и включите принтер.")
        } else {
            hint = L(
                "Common causes: the Scan window on the printer panel has " +
                "expired (press Scan on the panel, then Scan in the app " +
                "within ~30 seconds), or the scanner firmware is stuck — " +
                "unplug the printer's power cord for a minute and retry.",
                "Частые причины: истекло окно режима Scan на панели принтера " +
                "(нажмите Scan на панели и в течение ~30 секунд — «Сканировать» " +
                "в приложении), либо прошивка сканера зависла — обесточьте " +
                "принтер на минуту и повторите.")
        }

        let lastLine = text.split(whereSeparator: { $0.isNewline })
            .map(String.init)
            .last(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
            ?? ""
        setStatus(L("Scan failed.", "Не удалось отсканировать."), color: .systemRed)
        showAlert(
            title: L("Scan failed", "Ошибка сканирования"),
            text: lastLine.isEmpty ? hint : hint + "\n\n" + lastLine)
    }

    private func setBusy(_ busy: Bool) {
        scanButton.isEnabled = !busy
        modePopup.isEnabled = !busy
        dpiPopup.isEnabled = !busy
        formatPopup.isEnabled = !busy
        folderButton.isEnabled = !busy
        cancelButton.isHidden = !busy
        if !busy {
            elapsedTimer?.invalidate()
            elapsedTimer = nil
            scanStartTime = nil
        }
    }

    /// Rough size of one A4 page at the chosen settings.
    private func estimatedMB() -> Int {
        let bytesPerPixel = scanMode == "Color" ? 3 : 1
        let pixels = 8.27 * Double(scanDPI)! * 11.69 * Double(scanDPI)!
        return max(1, Int(pixels * Double(bytesPerPixel) / (1024 * 1024)))
    }

    @objc private func tickElapsed() {
        guard !finalizing, let start = scanStartTime,
              let proc = process, let output = scanOutput else { return }
        if !proc.isRunning {
            // The scan process has finished — finalize immediately based on
            // the result file. Do NOT read the pipe: the scan script leaves a
            // background timeout watcher holding it open for minutes, and a
            // blocking read here used to hang/stop responding.
            finalizing = true
            scanPipe = nil
            finishScan(process: proc, output: output, data: Data())
            finalizing = false
            return
        }
        let seconds = Int(Date().timeIntervalSince(start))
        let mm = seconds / 60, ss = seconds % 60
        setStatus(L(
            "Scanning… \(mm)m \(String(format: "%02d", ss))s elapsed. Estimated data: ~\(estimatedMB()) MB. The first block can take up to 30 seconds, then the page is read line by line — please wait.",
            "Сканирование… прошло \(mm) мин \(String(format: "%02d", ss)) с. Объём данных: ~\(estimatedMB()) МБ. Первый блок может занять до 30 секунд, дальше страница передаётся построчно — подождите."),
            color: .secondaryLabelColor)
    }

    @objc private func revealResult() {
        guard let output = lastOutput else { return }
        NSWorkspace.shared.activateFileViewerSelecting([output])
    }

    private func showAlert(title: String, text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        alert.alertStyle = .warning
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
