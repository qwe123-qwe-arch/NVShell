import SwiftUI

struct BoardPost: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var author: String
    var text: String
    var date: Date
    var likes: Int = 0
    var pinned: Bool = false
}

final class BoardStore: ObservableObject {
    @Published var posts: [BoardPost] = []
    private let url: URL

    init() {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        url = dir.appendingPathComponent("board.json")
        load()
    }

    func load() {
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([BoardPost].self, from: data) {
            posts = decoded
        } else {
            posts = [BoardPost(author: "NV Shell",
                               text: "留言板已就位，数据存在本机 Documents/board.json，卸载即清空。发第一条吧。",
                               date: Date(), likes: 0, pinned: true)]
            save()
        }
    }

    func save() {
        guard let data = try? JSONEncoder().encode(posts) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func add(author: String, text: String) {
        let body = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !body.isEmpty else { return }
        let name = author.trimmingCharacters(in: .whitespacesAndNewlines)
        posts.insert(BoardPost(author: name.isEmpty ? "匿名" : name, text: body, date: Date()), at: 0)
        save()
    }

    func delete(_ post: BoardPost) {
        posts.removeAll { $0.id == post.id }
        save()
    }

    func like(_ post: BoardPost) {
        guard let i = posts.firstIndex(where: { $0.id == post.id }) else { return }
        posts[i].likes += 1
        save()
    }
}

struct BoardView: View {
    @StateObject private var store = BoardStore()
    @AppStorage("board.nickname") private var nickname = ""
    @State private var draft = ""
    @State private var composing = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text("留言板")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                Text("\(store.posts.count) 条 · 本地")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.4))
                Spacer()
                Button {
                    withAnimation(.easeOut(duration: 0.15)) { composing.toggle() }
                    if composing { focused = true }
                } label: {
                    Label(composing ? "收起" : "写留言", systemImage: composing ? "chevron.down" : "square.and.pencil")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.cyan.opacity(0.25))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                }
            }
            .padding(.horizontal, 14)

            if composing {
                VStack(spacing: 6) {
                    TextField("昵称（可留空）", text: $nickname)
                        .textFieldStyle(.plain)
                        .font(.system(size: 12))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                    ZStack(alignment: .topLeading) {
                        TextEditor(text: $draft)
                            .scrollContentBackground(.hidden)
                            .font(.system(size: 12))
                            .frame(height: 62)
                            .padding(6)
                            .background(Color.white.opacity(0.07))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                            .focused($focused)
                        if draft.isEmpty {
                            Text("说点什么…")
                                .font(.system(size: 12))
                                .foregroundStyle(.white.opacity(0.3))
                                .padding(.horizontal, 11)
                                .padding(.vertical, 14)
                                .allowsHitTesting(false)
                        }
                    }

                    HStack {
                        Text("\(draft.count)/280")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.35))
                        Spacer()
                        Button {
                            store.add(author: nickname, text: String(draft.prefix(280)))
                            draft = ""
                            composing = false
                            focused = false
                        } label: {
                            Text("发布")
                                .font(.system(size: 12, weight: .bold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 6)
                                .background(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? Color.white.opacity(0.1) : Color.cyan)
                                .foregroundStyle(.black)
                                .clipShape(Capsule())
                        }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.horizontal, 14)
            }

            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(store.posts) { post in
                        card(post)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 8)
            }
        }
        .padding(.top, 8)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func card(_ post: BoardPost) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(String(post.author.prefix(1)).uppercased())
                    .font(.system(size: 10, weight: .bold))
                    .frame(width: 20, height: 20)
                    .background(Color.purple.opacity(0.45))
                    .foregroundStyle(.white)
                    .clipShape(Circle())
                Text(post.author)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.85))
                if post.pinned {
                    Text("置顶")
                        .font(.system(size: 9))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.orange.opacity(0.3))
                        .foregroundStyle(.orange)
                        .clipShape(Capsule())
                }
                Spacer()
                Text(post.date, format: .relative(presentation: .named))
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.3))
            }

            Text(post.text)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.9))
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 14) {
                Button {
                    withAnimation(.easeOut(duration: 0.12)) { store.like(post) }
                } label: {
                    Label("\(post.likes)", systemImage: "heart")
                        .font(.system(size: 10))
                        .foregroundStyle(.pink.opacity(0.9))
                }
                if !post.pinned {
                    Button {
                        store.delete(post)
                    } label: {
                        Label("删除", systemImage: "trash")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                }
                Spacer()
            }
        }
        .padding(10)
        .background(Color.white.opacity(post.pinned ? 0.08 : 0.05))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}
