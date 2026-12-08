import PastyCore
import SwiftUI

/// Тело карточки в зависимости от типа записи.
struct CardBody: View {
    let item: ClipItem
    let images: ImageCache

    var body: some View {
        switch item.kind {
        case .text, .richText:
            Text(item.previewText.prefix(600))
                .font(CodeApps.isCode(item.appBundleID)
                      ? .system(size: 11, design: .monospaced)
                      : .system(size: 12))
                .lineSpacing(1.5)
                .lineLimit(item.title == nil ? 7 : 6)
                .padding(.horizontal, 10)
                .padding(.top, 1)
        case .link:
            LinkBody(item: item, images: images)
        case .image:
            if let image = images.thumbnail(for: item) {
                Color.clear
                    .overlay { Image(nsImage: image).resizable().scaledToFill() }
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(alignment: .bottomLeading) {
                        if let w = item.imageWidth, let h = item.imageHeight {
                            Text(verbatim: "\(w)×\(h)")
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 5).padding(.vertical, 2)
                                .background(.black.opacity(0.45), in: Capsule())
                                .padding(5)
                        }
                    }
                    .padding(.horizontal, 8)
            } else {
                Image(systemName: "photo").font(.system(size: 30)).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        case .file:
            FileBody(item: item, images: images)
        case .color:
            let hex = item.colorHex ?? "#000000"
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: hex))
                .overlay(alignment: .bottomLeading) {
                    Text(item.previewText.count < 30 ? item.previewText : hex)
                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(HexColor.isLight(hex) ? Color.black.opacity(0.75) : .white)
                        .padding(8)
                }
                .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Color.primary.opacity(0.08)))
                .padding(.horizontal, 8)
        case .placeholder:
            VStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 22))
                    .foregroundStyle(.orange)
                Text(item.placeholder?.message ?? item.previewText)
                    .font(.system(size: 11.5))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct LinkBody: View {
    let item: ClipItem
    let images: ImageCache

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 6) {
                if let icon = images.linkIcon(for: item) {
                    Image(nsImage: icon).resizable().frame(width: 16, height: 16)
                        .clipShape(RoundedRectangle(cornerRadius: 3))
                }
                Text(item.linkTitle ?? item.linkHost ?? "Ссылка")
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(3)
            }
            Text(item.previewText)
                .font(.system(size: 11))
                .foregroundStyle(Color.accentColor)
                .lineLimit(3)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 10)
        .padding(.top, 1)
    }
}

private struct FileBody: View {
    let item: ClipItem
    let images: ImageCache

    var body: some View {
        let names = item.previewText.split(separator: "\n").map(String.init)
        VStack(spacing: 6) {
            ZStack {
                if item.fileCount > 1, let second = filePath(1) {
                    Image(nsImage: images.fileIcon(path: second)).resizable().frame(width: 44, height: 44)
                        .rotationEffect(.degrees(8)).offset(x: 8, y: -2).opacity(0.8)
                }
                if let first = filePath(0) {
                    Image(nsImage: images.fileIcon(path: first)).resizable().frame(width: 52, height: 52)
                }
            }
            .frame(height: 60)
            Text(names.first ?? "")
                .font(.system(size: 11.5, weight: .medium))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func filePath(_ index: Int) -> String? {
        let paths = item.searchText.split(separator: "\n").map(String.init)
        return paths.indices.contains(index) ? paths[index] : nil
    }
}
