import SwiftUI
import AppKit
import Combine

@main
struct UsageMonitorApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let service = UsageService()
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        let hostingController = NSHostingController(rootView: MenuBarView(service: service))
        hostingController.sizingOptions = .preferredContentSize

        popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = hostingController

        if let button = statusItem.button {
            button.action = #selector(togglePopover)
            button.target = self
        }

        updateStatusButton()

        service.$usages
            .combineLatest(service.$enabledProviders)
            .receive(on: RunLoop.main)
            .sink { [weak self] _, _ in
                self?.updateStatusButton()
            }
            .store(in: &cancellables)
    }

    private func updateStatusButton() {
        guard let button = statusItem.button else { return }

        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let textAttrs: [NSAttributedString.Key: Any] = [.font: font]
        let result = NSMutableAttributedString()
        var hasAny = false

        for usage in service.visibleUsages {
            guard let percent = usage.primaryRemainingPercent else { continue }
            if hasAny {
                result.append(NSAttributedString(string: "  ", attributes: textAttrs))
            }
            if let image = symbolAttachment(name: usage.provider.sfSymbol) {
                result.append(NSAttributedString(attachment: image))
                result.append(NSAttributedString(string: " \(percent)%", attributes: textAttrs))
            } else {
                result.append(NSAttributedString(string: "\(usage.provider.shortFallback):\(percent)%", attributes: textAttrs))
            }
            hasAny = true
        }

        if !hasAny {
            result.append(NSAttributedString(string: "표시안됨", attributes: textAttrs))
        }

        button.attributedTitle = result
    }

    private func symbolAttachment(name: String) -> NSTextAttachment? {
        let config = NSImage.SymbolConfiguration(pointSize: 12, weight: .medium)
        guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(config) else {
            return nil
        }
        image.isTemplate = true
        let attachment = NSTextAttachment()
        attachment.image = image
        attachment.bounds = CGRect(x: 0, y: -2, width: image.size.width, height: image.size.height)
        return attachment
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            if let contentVC = popover.contentViewController {
                contentVC.view.layoutSubtreeIfNeeded()
                let fitting = contentVC.view.fittingSize
                if fitting.width > 0, fitting.height > 0 {
                    popover.contentSize = fitting
                }
            }
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            NSApp.activate(ignoringOtherApps: true)
            popover.contentViewController?.view.window?.makeKey()
        }
    }
}
