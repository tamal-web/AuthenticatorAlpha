import SwiftUI

extension Color {
    static let alphaTeal = Color(red: 0.04, green: 0.43, blue: 0.38)
    static let alphaMint = Color(red: 0.82, green: 0.95, blue: 0.88)
    static let alphaCanvas = Color(uiColor: .systemGroupedBackground)
    static let alphaCard = Color(uiColor: .secondarySystemGroupedBackground)
}

struct AlphaButton: View {
    var title: String
    var icon: String = "arrow.right"
    var busy = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack {
                Spacer()
                if busy { ProgressView().tint(.white) } else { Text(title).fontWeight(.semibold); Image(systemName: icon) }
                Spacer()
            }.padding(.vertical, 18).foregroundStyle(.white)
                .background(Color.alphaTeal, in: RoundedRectangle(cornerRadius: 18))
        }.disabled(busy).buttonStyle(.plain)
    }
}

struct BrandMark: View {
    var size: CGFloat = 48
    var body: some View {
        Image(systemName: "shield.lefthalf.filled")
            .font(.system(size: size * 0.48, weight: .semibold))
            .foregroundStyle(Color.alphaTeal)
            .frame(width: size, height: size)
            .background(Color.alphaMint, in: RoundedRectangle(cornerRadius: size * 0.3))
            .accessibilityHidden(true)
    }
}

struct FormField<Content: View>: View {
    var title: String
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(title).font(.subheadline.weight(.medium))
            content.padding(16).background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.primary.opacity(0.08)))
        }
    }
}

struct InlineNotice: View {
    var text: String
    var symbol = "info.circle"
    var body: some View {
        Label(text, systemImage: symbol).font(.footnote).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true).padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.alphaCard, in: RoundedRectangle(cornerRadius: 16))
    }
}

struct ServiceIcon: View {
    var issuer: String
    private var color: Color {
        let palette: [Color] = [.alphaTeal, .blue, .indigo, .orange, .purple]
        return palette[issuer.unicodeScalars.reduce(0) { $0 + Int($1.value) } % palette.count]
    }
    var body: some View {
        Text(String(issuer.prefix(1)).uppercased()).font(.title2.weight(.bold))
            .foregroundStyle(color).frame(width: 48, height: 48)
            .background(color.opacity(0.1), in: RoundedRectangle(cornerRadius: 16)).accessibilityHidden(true)
    }
}
