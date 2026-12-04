import AppKit
import SwiftUI
import QRPocketCore

@main
enum QRPocketApp {
    @MainActor static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())
        if !arguments.isEmpty {
            do {
                let output = try PocketCLI.run(arguments: arguments)
                FileHandle.standardOutput.write(Data(output.utf8))
            } catch {
                FileHandle.standardError.write(Data((error.localizedDescription + "\n").utf8))
                exit(1)
            }
            return
        }
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    let model = AppModel()
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        installMenu()
        let iconURL = Bundle.main.url(forResource: "logo", withExtension: "webp")
            ?? Bundle.module.url(forResource: "logo", withExtension: "webp")
        if let url = iconURL, let image = NSImage(contentsOf: url) {
            NSApp.applicationIconImage = image
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "qrcode", accessibilityDescription: "QR Pocket 二维码管理")
            button.toolTip = "QR Pocket · 二维码随手可用"
            button.target = self
            button.action = #selector(togglePopover)
        }
        popover.behavior = .transient
        popover.contentSize = NSSize(width: 360, height: 530)
        popover.contentViewController = NSHostingController(rootView: QuickAccessView(model: model, openWindow: { [weak self] in self?.showWindow() }))
    }

    private func installMenu() {
        let menu = NSMenu()
        let appMenu = NSMenu(title: "QR Pocket")
        let open = appMenu.addItem(withTitle: "打开二维码库", action: #selector(openLibrary), keyEquivalent: "o")
        open.target = self
        let new = appMenu.addItem(withTitle: "新建二维码", action: #selector(createRecord), keyEquivalent: "n")
        new.target = self
        let save = appMenu.addItem(withTitle: "保存", action: #selector(saveRecord), keyEquivalent: "s")
        save.target = self
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隐藏 QR Pocket", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(withTitle: "退出 QR Pocket", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        menu.addItem(appItem)

        let fileMenu = NSMenu(title: "文件")
        fileMenu.addItem(withTitle: "关闭窗口", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        let fileItem = NSMenuItem()
        fileItem.submenu = fileMenu
        menu.addItem(fileItem)

        let edit = NSMenu(title: "编辑")
        for (title, action, key) in [("撤销", "undo:", "z"), ("剪切", "cut:", "x"),
                                     ("复制", "copy:", "c"), ("粘贴", "paste:", "v"), ("全选", "selectAll:", "a")] {
            edit.addItem(withTitle: title, action: Selector(action), keyEquivalent: key)
        }
        let editItem = NSMenuItem()
        editItem.submenu = edit
        menu.addItem(editItem)
        NSApp.mainMenu = menu
    }

    @objc private func openLibrary() { showWindow() }
    @objc private func createRecord() { showWindow(); model.newRecord() }
    @objc private func saveRecord() { model.save() }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown { popover.performClose(nil) } else {
            model.refreshFromDiskIfClean()
            NSApp.activate(ignoringOtherApps: true)
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    func showWindow() {
        model.refreshFromDiskIfClean()
        popover.performClose(nil)
        if window == nil {
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 740), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
            window.title = "QR Pocket"
            window.minSize = NSSize(width: 1120, height: 650)
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.contentViewController = NSHostingController(rootView: LibraryView(model: model))
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        model.confirmDiscard() ? .terminateNow : .terminateCancel
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
