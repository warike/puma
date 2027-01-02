import SwiftUI
#if os(iOS)
import UIKit
#else
import AppKit
#endif

/// A view laid out at a size in a window of its own that nothing shows and that takes no touch, so a test can read
/// what it built, change it and scroll it.
@MainActor final class Shown {
    #if os(iOS)
    private let window: UIWindow
    private let host: UIHostingController<AnyView>
    #else
    private let window: NSWindow
    private let host: NSHostingView<AnyView>
    #endif

    init(_ view: some View, size: CGSize) {
        #if os(iOS)
        host = UIHostingController(rootView: AnyView(view))
        window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.isUserInteractionEnabled = false
        window.rootViewController = host
        window.isHidden = false
        #else
        host = NSHostingView(rootView: AnyView(view))
        window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.ignoresMouseEvents = true
        window.contentView = host
        #endif
        lay()
    }

    func show(_ view: some View) {
        host.rootView = AnyView(view)
        lay()
    }

    /// Up the content by `points`, and lays out what comes into view.
    func scroll(by points: CGFloat) {
        #if os(iOS)
        guard let scroll = Self.scrollView(in: host.view) else { return }
        scroll.contentOffset.y = max(0, scroll.contentOffset.y - points)
        #else
        guard let scroll = Self.scrollView(in: host) else { return }
        let clip = scroll.contentView
        clip.scroll(to: NSPoint(x: 0, y: max(0, clip.bounds.origin.y - points)))
        scroll.reflectScrolledClipView(clip)
        #endif
        lay()
    }

    func close() {
        #if os(iOS)
        window.isHidden = true
        #else
        window.close()
        #endif
    }

    private func lay() {
        #if os(iOS)
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        #else
        host.layoutSubtreeIfNeeded()
        #endif
        CATransaction.flush()
    }

    #if os(iOS)
    private static func scrollView(in view: UIView) -> UIScrollView? {
        if let scroll = view as? UIScrollView { return scroll }
        return view.subviews.lazy.compactMap(scrollView(in:)).first
    }
    #else
    private static func scrollView(in view: NSView) -> NSScrollView? {
        if let scroll = view as? NSScrollView { return scroll }
        return view.subviews.lazy.compactMap(scrollView(in:)).first
    }
    #endif

    /// Megabytes that count against this process: what the system calls its footprint.
    static func footprint() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let task = task_self_trap()
        defer { mach_port_deallocate(task_self_trap(), task) }
        let status = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(task, task_flavor_t(TASK_VM_INFO), $0, &count) } }
        return status == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : 0
    }
}
