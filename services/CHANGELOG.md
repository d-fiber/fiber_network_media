## 2.0.0

### Breaking changes

`NetworkMediaStore` names its media with a selector, then says what to do with them: `store.all.get()`, `store.kind(MediaKind.image).delete()`, `store.url(url).delete()`, `store.olderThan(age: age).delete()`. It is built with no I/O, set up with `initialize`, and exposes `isInitialized`. To migrate, replace each name of the left column by the one on its right:

| Removed | Replacement |
| --- | --- |
| `await NetworkMediaStore.open()` | `final store = NetworkMediaStore(); await store.initialize();` |
| `NetworkMediaStore.of(entries: entries, files: files)` | `NetworkMediaStore.of(files)`, then `await store.initialize(isInMemory: true)` in a test |
| `store.close()` | `await store.dispose()` |
| `store.entries()` | `store.all.get()` |
| `store.entries(kind: kind)` | `store.kind(kind).get()` |
| `store.totalBytes()` | `store.all.totalBytes()` |
| `store.totalBytes(kind: kind)` | `store.kind(kind).totalBytes()` |
| `await store.clear()` | `await store.all.delete()` |
| `await store.clear(kind: kind)` | `await store.kind(kind).delete()` |
| `await store.remove(url)` | `await store.url(url).delete()` |
| `await store.pruneExpired(kind: kind)` | `await store.expired(kind: kind).delete()` |
| `await store.pruneOlderThan(age, kind: kind)` | `await store.olderThan(age: age, kind: kind).delete()` |

* `NetworkMediaStore()` reads nothing; `await store.initialize()` brings the table up to date and takes its lease. `isInitialized` turns `true` once it completes and `false` after `dispose`. A second `initialize` returns at once, and `initialize` after `dispose` sets the store up again. A selector used before `initialize` completes, or after `dispose`, throws a `NotInitializedError`.

### Features

* `StoredMediaSelection`, what `all`, `kind(kind)`, `expired()` and `olderThan(age:)` give: `get`, `count`, `totalBytes` and `delete`, which deletes the rows, then their files, then tells the app, batch after batch.
* `StoredMediaAtUrl`, what `url(url)` gives: `get`, `exists` and `delete`.
* The library exports `Observable` and `NotInitializedError`.
* Requires `fiber_network_media` 3.0.0 or later, its latest version.

## 1.1.1

* Requires `fiber_network_media` 2.0.2 or later, its latest version.

## 1.1.0

* Requires `fiber_network_media` 2.0.0 or later, its latest version.

## 1.0.4

* Requires `fiber_network_media` 1.0.6 or later, its latest version.

## 1.0.3

* Requires `fiber_network_media` 1.0.5 or later, its latest version.

## 1.0.2

* Requires `fiber_network_media` 1.0.4 or later, its latest version.

## 1.0.1

* Requires `fiber_network_media` 1.0.1, `clock` 1.1.3 and `meta` 1.19.0 or later, their latest versions.

## 1.0.0

* Adds `NetworkMediaStore`, which reads the media the app keeps from the network, opened with `NetworkMediaStore.open` and released with `close`.
* Lists the stored media with `entries`, as `StoredMedia` with their URL, kind, type, size and dates, the one used least recently first.
* Counts the room each kind takes with `usage`, as `MediaUsage`, and `totalBytes`.
* Clears every medium or the media of one `MediaKind` with `clear`, and one URL with `remove`.
* Prunes the expired media with `pruneExpired`, the media unused for a time with `pruneOlderThan`, and the least recently used ones over a budget with `keepUnder`.
* Deletes the entries, then their files, batch after batch, then tells the app, which drops the images it decoded of them.
* Deletes the entries alone in a browser, which keeps the bytes in its own HTTP cache.
* Adds `NetworkMediaStore.of`, which opens a store on the entries and the files a test gives.
