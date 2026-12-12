import SwiftUI
import Foundation

struct NVTrashEntry: Identifiable {
    let id = UUID()
    let name: String
    let detail: String
    let isDir: Bool

    static func scan() -> [NVTrashEntry] {
        let fm = FileManager.default
        guard let doc = fm.urls(for: .documentDirectory, in: .userDomainMask).first else { return [] }
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        guard let list = try? fm.contentsOfDirectory(at: doc, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { return [] }
        var out: [NVTrashEntry] = []
        for u in list {
            let v = try? u.resourceValues(forKeys: Set(keys))
            let isDir = v?.isDirectory ?? false
            var detail = isDir ? "文件夹" : ""
            if !isDir, let sz = v?.fileSize {
                detail = ByteCountFormatter.string(fromByteCount: Int64(sz), countStyle: .file)
            }
            out.append(NVTrashEntry(name: u.lastPathComponent, detail: detail, isDir: isDir))
        }
        return out.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

struct NVMaxTrashRealView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var items: [NVTrashEntry] = []
    @State private var loaded = false

    var body: some View {
        ZStack {
            nvMaxPage.ignoresSafeArea()
            VStack(spacing: 0) {
                header
                if items.isEmpty {
                    Spacer()
                    emptyState
                    Spacer()
                } else {
                    content
                }
                Spacer(minLength: 20)
            }
            .padding(.horizontal, 16)
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            items = NVTrashEntry.scan()
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button { dismiss() } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(nvMaxInk)
                    .frame(width: 40, height: 40, alignment: .leading)
            }
            .buttonStyle(.plain)
            Spacer()
            Text("回收站")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(nvMaxInk)
            Spacer()
            Image(systemName: "line.3.horizontal.decrease")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(nvMaxInk)
            Image(systemName: "ellipsis")
                .font(.system(size: 18, weight: .semibold))
                .rotationEffect(.degrees(90))
                .foregroundStyle(nvMaxInk)
                .padding(.leading, 6)
        }
        .padding(.trailing, 2)
        .padding(.top, 6)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Text("回收站为空")
                .font(.system(size: 21, weight: .bold))
                .foregroundStyle(nvMaxInk)
            Text("从 NV 首页删除的工程会保存在这里")
                .font(.system(size: 14))
                .foregroundStyle(nvMaxGray)
        }
    }

    private var content: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                ForEach(items) { it in
                    HStack(spacing: 12) {
                        Image(systemName: it.isDir ? "folder" : "doc")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(nvMaxBlue)
                            .frame(width: 30)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(it.name)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(nvMaxInk)
                                .lineLimit(1)
                            Text(it.detail)
                                .font(.system(size: 13))
                                .foregroundStyle(nvMaxGray)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
                }
            }
            .padding(.top, 12)
        }
        .scrollIndicators(.hidden)
    }
}
