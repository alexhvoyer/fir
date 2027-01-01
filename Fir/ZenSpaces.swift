import SwiftUI

/// Changes made here to Zen's records, laid over whatever was fetched. One stays after it lands too: a read
/// that began before it still has the old record.
struct ZenEdits {
    typealias Change = ([String: Any]) -> [String: Any]
    private struct Edit {
        let id = UUID()
        let record: String
        let change: Change
        var landed = false
    }
    private var edits: [Edit] = []

    var landed: Set<UUID> { Set(edits.filter(\.landed).map(\.id)) }

    mutating func add(_ change: @escaping Change, to record: String) -> UUID {
        let edit = Edit(record: record, change: change)
        edits.append(edit)
        return edit.id
    }

    mutating func land(_ id: UUID) {
        if let index = edits.firstIndex(where: { $0.id == id }) { edits[index].landed = true }
    }

    mutating func drop(_ ids: Set<UUID>) { edits.removeAll { ids.contains($0.id) } }

    func applied(to records: [[String: Any]]) -> [[String: Any]] {
        var records = records
        for edit in edits {
            guard let index = records.firstIndex(where: { $0["id"] as? String == edit.record }),
                  let data = records[index]["data"] as? [String: Any] else { continue }
            records[index]["data"] = edit.change(data)
        }
        return records
    }
}

/// Zen's synced sidebar, decoded from the "spaces" collection (see zen-browser/desktop
/// src/zen/sync/ZenSpacesSyncModel.sys.mjs). Zen syncs pinned and folder tabs only.
struct ZenWorkspaces {
    struct Tab: Identifiable, Hashable {
        let id: String
        let title: String
        let url: URL?
    }

    struct Folder: Identifiable, Hashable {
        let id: String
        let name: String
        let tabs: [Tab]
        /// Every record under it, splits and subfolders too, so deleting the folder leaves none behind.
        let recordIDs: [String]
    }

    struct Space: Identifiable {
        let id: String
        let name: String
        let icon: String?
        let color: Color?
        let tabs: [Tab]
        let folders: [Folder]
        /// The container whose essentials Zen shows in this space.
        let container: String
    }

    let spaces: [Space]
    /// Every record, placed in a workspace or not.
    let recordIDs: Set<String>
    /// Each workspace's folders in Zen's order, for the deck's stacks; comparable, so a change can be noticed.
    var foldersBySpace: [String: [Folder]] {
        Dictionary(uniqueKeysWithValues: spaces.filter { !$0.folders.isEmpty }.map { ($0.id, $0.folders) })
    }
    /// Zen keeps essentials per container, and a space shows only its own container's.
    private let essentialsByContainer: [String: [Tab]]

    /// A space's essentials; outside any space, the default container's.
    func essentials(in space: Space?) -> [Tab] {
        essentialsByContainer[space?.container ?? Self.defaultContainer] ?? []
    }

    /// Every essential and loose pinned tab, by record id: the tiles a tab may have been opened from.
    var tileIDs: Set<String> {
        Set(essentialsByContainer.values.flatMap { $0.map(\.id) } + spaces.flatMap { $0.tabs.map(\.id) })
    }

    static let defaultContainer = "default"

    /// A faulty record can name an id twice, and ids key dictionaries and views.
    private static func unique<Item>(_ items: [Item], by id: (Item) -> String) -> [Item] {
        var seen = Set<String>()
        return items.filter { seen.insert(id($0)).inserted }
    }

    init(records: [[String: Any]]) {
        var byId: [String: (kind: String, data: [String: Any])] = [:]
        for record in records where record["deleted"] as? Bool != true {
            guard let id = record["id"] as? String, let kind = record["kind"] as? String,
                  let data = record["data"] as? [String: Any] else { continue }
            byId[id] = (kind, data)
        }
        recordIDs = Set(byId.keys)

        func tab(_ id: String) -> Tab? {
            guard let entry = byId[id], entry.kind == "tab" else { return nil }
            let data = entry.data
            let title = (data["staticLabel"] as? String) ?? (data["title"] as? String) ?? ""
            return Tab(id: id, title: title, url: (data["url"] as? String).flatMap(URL.init(string:)))
        }

        /// Tabs under a child id, flattening splits and nested folders.
        func tabs(under id: String, depth: Int = 0) -> [Tab] {
            guard depth < 8, let entry = byId[id] else { return [] }
            switch entry.kind {
            case "tab": return tab(id).map { [$0] } ?? []
            case "split": return (entry.data["tabs"] as? [String] ?? []).compactMap(tab)
            case "folder":
                return (entry.data["children"] as? [String] ?? []).flatMap { tabs(under: $0, depth: depth + 1) }
            default: return []
            }
        }

        func descendants(of id: String, depth: Int = 0) -> [String] {
            guard depth < 8, let entry = byId[id] else { return [] }
            let children = entry.data[entry.kind == "split" ? "tabs" : "children"] as? [String] ?? []
            return children.filter { byId[$0] != nil }.flatMap { [$0] + descendants(of: $0, depth: depth + 1) }
        }

        let layout = byId["layout"]?.data
        // Zen's order, then any workspace it hasn't placed yet, such as one just added on this iPhone.
        let listed = Self.unique(layout?["spaces"] as? [String] ?? []) { $0 }
        let order = listed + byId.filter { $0.value.kind == "space" && !listed.contains($0.key) }.map(\.key).sorted()

        spaces = order.compactMap { uuid in
            guard let data = byId[uuid]?.data else { return nil }
            var looseTabs: [Tab] = []
            var folders: [Folder] = []
            // `children` gives the order but Zen leaves it empty for pinned tabs, so also
            // collect top-level items that point at this space through workspaceUuid.
            let ordered = Self.unique(data["children"] as? [String] ?? []) { $0 }
            let pointing = byId
                .filter { id, entry in
                    entry.data["workspaceUuid"] as? String == uuid
                        // A folder's record names itself as `folderId`.
                        && (entry.kind == "folder" || entry.data["folderId"] as? String == nil)
                        && entry.data["parentFolderId"] as? String == nil
                        && entry.data["essential"] as? Bool != true
                        && !ordered.contains(id)
                }
                .map(\.key)
                .sorted()
            for child in ordered + pointing {
                if byId[child]?.kind == "folder" {
                    let name = byId[child]?.data["name"] as? String ?? String(localized: "Folder")
                    // A tab another device put in the folder names it before the folder's list catches up.
                    let listed = Self.unique(tabs(under: child), by: \.id)
                    let joined = byId
                        .filter { $0.value.kind == "tab" && $0.value.data["folderId"] as? String == child }
                        .map(\.key).sorted().compactMap(tab)
                        .filter { joined in !listed.contains { $0.id == joined.id } }
                    folders.append(Folder(id: child, name: name, tabs: listed + joined, recordIDs: descendants(of: child)))
                } else {
                    looseTabs += tabs(under: child)
                }
            }
            return Space(
                id: uuid,
                name: (data["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? String(localized: "Space"),
                icon: Self.emojiIcon(data["icon"]),
                color: Self.themeColor(data["theme"]),
                tabs: Self.unique(looseTabs, by: \.id),
                folders: folders,
                container: data["containerGuid"] as? String ?? Self.defaultContainer
            )
        }

        let essentialIds = layout?["essentials"] as? [String: [String]] ?? [:]
        essentialsByContainer = essentialIds.mapValues { Self.unique($0) { $0 }.compactMap(tab) }
    }

    /// Zen stores either an emoji or a chrome:// icon path; only the emoji is usable here.
    private static func emojiIcon(_ value: Any?) -> String? {
        guard let icon = value as? String, !icon.isEmpty, !icon.contains("/") else { return nil }
        return icon
    }

    /// First gradient stop, stored as `{ c: [r, g, b] }` in 0...255.
    private static func themeColor(_ value: Any?) -> Color? {
        guard let theme = value as? [String: Any],
              let first = (theme["gradientColors"] as? [[String: Any]])?.first,
              let rgb = first["c"] as? [Double], rgb.count >= 3 else { return nil }
        return Color(red: rgb[0] / 255, green: rgb[1] / 255, blue: rgb[2] / 255)
    }
}
