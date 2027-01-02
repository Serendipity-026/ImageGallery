import SwiftUI

struct DiskTreeNode: Identifiable {
    let root: DiskFolder
    let path: [String]
    let depth: Int
    let volume: DiskFolder
    var id: SidebarSelection { .diskFolder(root.id, path) }
    var title: String { depth == 0 ? volume.name : path.last ?? root.name }
    var url: URL {
        path.reduce(URL(fileURLWithPath: root.path, isDirectory: true)) {
            $0.appendingPathComponent($1, isDirectory: true)
        }
    }
    var symbol: String {
        if depth == 0 { return volume.path == "/" ? "internaldrive" : "externaldrive" }
        return "folder"
    }
}

/// Translate absolute bookmark paths into branches of the longest matching mount.
/// A disconnected /Volumes entry must never appear under the startup disk.
struct DiskHierarchy {
    let volumes: [DiskFolder]
    let grants: [String: DiskFolder]
    var branches: [String: Set<String>] = [:]

    init(volumes: [DiskFolder], grants: [DiskFolder]) {
        self.volumes = volumes
        self.grants = Dictionary(grants.map { ($0.path, $0) }, uniquingKeysWith: { first, _ in first })
        for grant in grants {
            guard let volume = mount(for: grant.path) else { continue }
            var parent = volume.path
            for component in relative(grant.path, to: volume.path) {
                branches[parent, default: []].insert(component)
                parent = childPath(parent, component)
            }
        }
    }

    func mount(for path: String) -> DiskFolder? {
        volumes.filter {
            if $0.path == "/" { return !path.hasPrefix("/Volumes/") }
            return path == $0.path || path.hasPrefix($0.path + "/")
        }.max { $0.path.count < $1.path.count }
    }

    private func childPath(_ parent: String, _ name: String) -> String {
        (parent == "/" ? "/" : parent + "/") + name
    }

    func relative(_ path: String, to root: String) -> [String] {
        path.dropFirst(root.count).split(separator: "/").map(String.init)
    }

    func node(at path: String) -> DiskTreeNode? {
        guard let volume = mount(for: path) else { return nil }
        return relative(path, to: volume.path).reduce(node(volume)) { child($1, of: $0) }
    }

    func node(_ volume: DiskFolder) -> DiskTreeNode {
        DiskTreeNode(root: grants[volume.path] ?? volume, path: [], depth: 0, volume: volume)
    }

    func child(_ name: String, of parent: DiskTreeNode) -> DiskTreeNode {
        let grant = grants[childPath(parent.url.path, name)]
        return DiskTreeNode(
            root: grant ?? parent.root, path: grant == nil ? parent.path + [name] : [],
            depth: parent.depth + 1, volume: parent.volume)
    }
}

@Observable @MainActor
final class DiskTree {
    var expanded: Set<SidebarSelection> = []
    private var children: [SidebarSelection: [String]] = [:]
    private var unavailable: Set<SidebarSelection> = []

    func rows(_ hierarchy: DiskHierarchy) -> [DiskTreeNode] {
        var result: [DiskTreeNode] = []
        func append(_ node: DiskTreeNode) {
            result.append(node)
            guard expanded.contains(node.id) else { return }
            // A sandboxed parent may only expose the route to a granted child.
            let names = children[node.id] ?? (hierarchy.branches[node.url.path] ?? []).sorted()
            for name in names { append(hierarchy.child(name, of: node)) }
        }
        for volume in hierarchy.volumes { append(hierarchy.node(volume)) }
        return result
    }

    // Entering a visible folder from the grid expands just its parent.
    // Choosing a bookmark must never trigger scans all the way from /.
    func reveal(_ selection: SidebarSelection?, in hierarchy: DiskHierarchy) {
        guard case .diskFolder(let id, let path) = selection, !path.isEmpty else { return }
        let parent = SidebarSelection.diskFolder(id, Array(path.dropLast()))
        if rows(hierarchy).contains(where: { $0.id == parent }) { expanded.insert(parent) }
    }

    func toggle(_ node: DiskTreeNode) {
        if !expanded.insert(node.id).inserted {
            expanded.remove(node.id)
            children[node.id] = nil
            unavailable.remove(node.id)
        }
    }

    func failed(_ node: DiskTreeNode) -> Bool { unavailable.contains(node.id) }

    func watch(_ node: DiskTreeNode) async {
        guard expanded.contains(node.id) else { return }
        do {
            let root = node.root
            let path = node.path
            let access = try await Task.detached(priority: .userInitiated) { try DirectoryAccess.open(root).access }
                .value
            let directory = access.directory(path)
            let monitor = DiskDirectoryWatch()
            defer { Task { await monitor.stop() } }
            for await _ in await monitor.start(directory, initial: true) {
                let scan = Task.detached(priority: .userInitiated) {
                    try DiskItem.read(directory, root: access.url, directoriesOnly: true).map(\.name)
                }
                let names = try await withTaskCancellationHandler {
                    try await scan.value
                } onCancel: {
                    scan.cancel()
                }
                guard !Task.isCancelled else { return }
                unavailable.remove(node.id)
                if children[node.id] != names { children[node.id] = names }
            }
        } catch {
            guard !Task.isCancelled else { return }
            unavailable.insert(node.id)
            children[node.id] = nil
        }
    }
}

extension PhotosSidebar {
    var diskHierarchy: DiskHierarchy {
        DiskHierarchy(volumes: diskFolders.sources, grants: diskFolders.roots)
    }

    func diskNodeRow(_ node: DiskTreeNode) -> some View {
        let open = diskTree.expanded.contains(node.id)
        return HStack(spacing: 0) {
            Button {
                diskTree.toggle(node)
            } label: {
                Image(systemName: open ? "chevron.down" : "chevron.right")
                    .font(Typography.sectionChevron)
                    .foregroundStyle(Surface.textSecondary).frame(width: 18, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel((open ? Copy.Library.diskTreeCollapse : Copy.Library.diskTreeExpand) + node.title)
            .accessibilityIdentifier("diskDisclosure-" + node.title)
            row(node.title, systemImage: node.symbol, count: nil, tag: node.id)
                .help(node.url.path)
                .accessibilityIdentifier(
                    node.depth == 0 ? "diskVolume-" + node.volume.path : "diskDirectory-" + node.title)
            if open && diskTree.failed(node) {
                Button {
                    authorize(node)
                } label: {
                    Image(systemName: "lock")
                }
                .buttonStyle(.plain).help(Copy.Library.diskTreeAuthorizeFolderHelp)
            }
        }
        .padding(.leading, CGFloat(min(node.depth, 8)) * 11)
        .contextMenu {
            Button(Copy.Library.diskTreeAuthorizeFolder) { authorize(node) }
            if !node.root.isVolume && node.path.isEmpty {
                Button(Copy.Library.diskTreeRemoveFromSidebar) {
                    if case .diskFolder(let id, _) = selection, id == node.root.id { selectSidebar(.all) }
                    diskFolders.remove(node.root.id)
                }
            }
        }
        .task(id: open ? node.root : nil) { if open { await diskTree.watch(node) } }
    }

    private func authorize(_ node: DiskTreeNode) {
        diskFolders.choose(at: node.url) { selectSidebar(.diskFolder($0)) }
    }
}
