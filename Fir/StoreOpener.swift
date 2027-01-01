import UIKit
import Synchronization

/// Opens a store on first use. A failed open, as while the phone is locked, is tried again once data
/// protection lifts or the app is next active, not on every access.
final class StoreOpener<Store>: @unchecked Sendable {
    private let open: () throws -> Store
    private let lock = NSLock()
    private var store: Store?
    /// Apart from the lock: the main thread clears it and mustn't wait out a slow open.
    private let failed = Atomic(false)
    private var observers: [NSObjectProtocol] = []

    init(_ open: @escaping () throws -> Store) {
        self.open = open
        let names = [UIApplication.protectedDataDidBecomeAvailableNotification, UIApplication.didBecomeActiveNotification]
        observers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { [weak self] _ in
                self?.failed.store(false, ordering: .relaxed)
            }
        }
    }

    var value: Store? {
        lock.withLock {
            if store == nil, !failed.load(ordering: .relaxed) {
                store = try? open()
                failed.store(store == nil, ordering: .relaxed)
            }
            return store
        }
    }
}

/// Deletes a store's files where the store itself can't be wiped, as with a damaged database.
enum StoreFiles {
    private static func key(_ name: String) -> String { "deleteAtOpening-\(name)" }

    /// `result` is the store's own answer, nil if it couldn't be opened: its files go at once then. One open but
    /// failing keeps writing, so its files go before the next launch opens it.
    static func wiped(_ name: String, by result: Bool?) -> Bool {
        let gone = result ?? delete(name)
        UserDefaults.standard.set(!gone, forKey: key(name))
        return gone
    }

    /// Before a store opens.
    static func deleteIfOwed(_ name: String) {
        guard UserDefaults.standard.bool(forKey: key(name)), delete(name) else { return }
        UserDefaults.standard.removeObject(forKey: key(name))
    }

    private static func delete(_ name: String) -> Bool {
        let path = URL.applicationSupportDirectory.appending(path: name).path
        for suffix in ["-wal", "-shm", ""] { try? FileManager.default.removeItem(atPath: path + suffix) }
        return !FileManager.default.fileExists(atPath: path)
    }
}
