import PumaCore
@testable import PumaUI
import SwiftUI
import Testing
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// A toast's size: on the phone every word at the largest sizes of text and no wider than the phone; on the Mac one
/// width, and two lines, as it always was.
@MainActor @Suite struct ToastPartsTests {
    private static let line = "Turn it on in Settings, then come back to Puma to dictate, take notes in a meeting and hear the room again."

    private func size(of toast: Toast, width: CGFloat, text: DynamicTypeSize = .large) -> CGSize {
        fit(ToastStack([toast], in: .window, act: { _ in }, dismiss: { _ in }), width: width, text: text)
    }

    private func fit(_ view: some View, width: CGFloat, text: DynamicTypeSize) -> CGSize {
        let room = CGSize(width: width, height: 2_000), sized = view.environment(\.dynamicTypeSize, text)
        #if os(macOS)
        return NSHostingController(rootView: sized).sizeThatFits(in: room)
        #else
        return UIHostingController(rootView: sized).sizeThatFits(in: room)
        #endif
    }

    private func toast(saying line: String, action: Toast.Action? = nil) -> Toast {
        Toast(.warning, "Puma can't use the microphone", line: line, action: action)
    }

    /// At the largest sizes a longer line makes a taller toast: nothing is cut at two lines.
    @Test func aToastShowsAllItsWordsAtTheLargestSizes() {
        let short = toast(saying: Self.line), long = toast(saying: Self.line + " " + Self.line)
        #expect(size(of: long, width: 390, text: .accessibility5).height > size(of: short, width: 390, text: .accessibility5).height)
    }

    /// At the largest sizes its button stands under the words, so they keep the width they have without one.
    @Test func aToastsButtonStandsUnderItsWordsAtTheLargestSizes() {
        let turnOn = Toast.Action("Turn on") {}
        let bare = size(of: toast(saying: Self.line), width: 390, text: .accessibility5).height
        let withButton = size(of: toast(saying: Self.line, action: turnOn), width: 390, text: .accessibility5).height
        let button = fit(Button("Turn on") {}.buttonStyle(.filled(isMain: true)), width: 390, text: .accessibility5).height
        #expect(withButton <= bare + button + Space.s + Space.xxs + 1, "the words were squeezed beside the button: \(withButton) against \(bare) + \(button)")
    }

    /// At the usual size a toast keeps to two lines, as the Mac's always did.
    @Test func aToastKeepsToTwoLinesAtTheUsualSize() {
        let short = toast(saying: Self.line), long = toast(saying: Self.line + " " + Self.line)
        #expect(size(of: long, width: 390).height == size(of: short, width: 390).height)
    }

    #if os(macOS)
    /// The Mac's toast has one width, whatever room its window gives it.
    @Test func theMacsToastKeepsItsOneWidth() {
        for room in [CGFloat(1_000), 300] { #expect(size(of: Toast(.success, "Copied"), width: room).width == Metrics.toast, "in \(room)") }
    }
    #else
    /// The phone's toast is as wide as the Mac's where the phone allows, and no wider than the phone.
    @Test func thePhonesToastIsNoWiderThanThePhone() {
        #expect(size(of: toast(saying: Self.line), width: 1_000).width == Metrics.toast)
        #expect(size(of: toast(saying: Self.line), width: 320).width <= 320)
    }
    #endif
}
