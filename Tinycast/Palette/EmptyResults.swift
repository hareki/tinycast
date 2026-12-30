import SwiftUI

struct EmptyResults<Icon: View>: View {
    @Environment(\.metrics) private var metrics
    let text: String
    var detail: String?
    @ViewBuilder let icon: Icon

    var body: some View {
        VStack(spacing: metrics.spacing.md) {
            icon.font(.largeTitle)
                .symbolRenderingMode(.hierarchical).foregroundStyle(.tertiary)
                .padding(.bottom, metrics.scaled(24) - metrics.spacing.md)
            Text(text).foregroundStyle(.secondary)
            if let detail {
                Text(detail)
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: metrics.scaled(470))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EmptyResults where Icon == Image {
    init(text: String, detail: String? = nil, systemImage: String = "magnifyingglass") {
        self.init(text: text, detail: detail) { Image(systemName: systemImage) }
    }
}
