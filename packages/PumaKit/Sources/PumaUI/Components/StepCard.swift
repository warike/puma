import SwiftUI

/// "Identifying who said what… Step 2 of 3", with the voices being sorted next to it.
struct StepCard: View {
    let title: String
    let step: Int
    let steps: Int

    init(_ title: String, step: Int, of steps: Int) {
        self.title = title
        self.step = step
        self.steps = steps
    }

    var body: some View {
        HStack(spacing: Space.m) {
            VStack(alignment: .leading, spacing: Space.xs) {
                Text(title).textStyle(.rowStrong)
                Text("Step \(step) of \(steps)").textStyle(.detail, .soft)
            }
            .fixedSize()
            Spacer(minLength: 0)
            SortingPicture()
        }
        .padding(.horizontal, Space.xl).frame(height: Metrics.stepCard).surface(.quiet)
    }
}
