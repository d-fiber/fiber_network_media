## 3.0.0

### Breaking changes

`MediaCacheEntries` and `MediaEntries` name their entries with a selector, then say what to do with them: `entries.key(key).get()`, `entries.kind(MediaKind.video).totalBytes()`, `entries.all.delete()`. `MediaEntries` is built with no I/O, set up with `initialize`, and exposes `isInitialized`. To migrate, replace each name of the left column by the one on its right:

| Removed | Replacement |
| --- | --- |
| `await openMediaCache()` | `final entries = MediaCacheEntries(); await entries.initialize();` |
| `await openMediaCacheInMemory()` | `final entries = MediaCacheEntries(); await entries.initialize(isInMemory: true);` |
| `await MediaEntries.open()` | `final entries = MediaEntries(); await entries.initialize();` |
| `await MediaEntries.inMemory()` | `final entries = MediaEntries(); await entries.initialize(isInMemory: true);` |
| `entries.close()` | `await entries.dispose()` |
| `entries.find(key)` | `entries.key(key).get()` |
| `entries.findByUrl(url)` | `entries.url(url).get()` |
| `entries.delete(keys)` | `entries.keys(keys).delete()` |
| `entries.clear()` | `entries.all.delete()` |
| `entries.clear(kind: kind)` | `entries.kind(kind).delete()` |
| `entries.markUsed(keys: keys, at: at)` | `entries.keys(keys).markUsed(at)` |
| `entries.expired(now: now, limit: limit)` | `entries.all.expired(now: now, limit: limit)` |
| `entries.expired(now: now, limit: limit, kind: kind)` | `entries.kind(kind).expired(now: now, limit: limit)` |
| `entries.leastRecentlyUsed(limit: limit)` | `entries.all.oldestUsed(limit)` |
| `entries.leastRecentlyUsed(limit: limit, kind: kind)` | `entries.kind(kind).oldestUsed(limit)` |
| `entries.totalBytes()` | `entries.all.totalBytes()` |
| `entries.totalBytes(kind: kind)` | `entries.kind(kind).totalBytes()` |
| `entries.count()` | `entries.all.count()` |
| `entries.count(kind: kind)` | `entries.kind(kind).count()` |
| `entries.fileNames()` | `entries.all.fileNames()` |
| `entries.fileNames(kind: kind)` | `entries.kind(kind).fileNames()` |
| `entries.fileNamesOf(keys)` | `entries.keys(keys).fileNames()` |
| `entries.saveAll(list)` | `entries.all.save(list)` |

* `MediaEntries()` and `MediaCacheEntries()` read nothing; `await entries.initialize()` brings the table up to date and takes its lease. `isInitialized` turns `true` once it completes and `false` after `dispose`. A second `initialize` returns at once, two at the same time share one setup, and `initialize` after `dispose` sets the entries up again. A selector used before `initialize` completes, or after `dispose`, throws a `NotInitializedError` naming `MediaEntries`.
* Extras whose names repeat are stored as a JSON list of `[name, value]` pairs, so that each one comes back from the column as it was saved: `[tag: a, codec: avc1, tag: b]` used to come back as `[tag: b, codec: avc1]`. Extras of distinct names keep their JSON object, so the columns written by 2.x read as before. A column that holds other JSON throws a `FormatException` instead of a `TypeError`.
* `markUsed`, `delete` and `save` throw when the table refuses the write. The table of the entries has no rule that refuses one, so no call that worked throws.

### Features

* `MediaEntrySelection`, what `keys(keys)` and `kind(kind)` give: `get`, `stream`, `count`, `exists`, `delete`, `markUsed(at)`, `totalBytes()`, `fileNames()`, `expired(now:, limit:)` and `oldestUsed(limit)`. `all` gives `AllMediaEntries`, which adds `save(list)`, in one transaction.
* `key(key)` and `url(url)` give a `KeySelection` of `fiber_database`: `get`, `require`, `stream`, `count`, `exists` and `delete`.
* `stream()` of any selection gives its entries now, then again after each write that changes them.
* `package:fiber_network_media/fiber_network_media.dart` and `package:fiber_network_media/caching.dart` export `Observable` and `NotInitializedError` of `fiber_observable`.
* Requires `fiber_database` 3.1.0 and `fiber_observable` 4.0.0, their latest versions. The generated tables ignore only the lints, with `// ignore_for_file: type=lint`.

## 2.0.2

* `MediaFiles.write` runs two writes of one name one after the other, so the file holds the bytes of one of them instead of a mix of both.
* `MediaFiles.write` answers the size of the file on the disk. A resume from an offset whose partial file is gone or shorter used to answer the offset plus the bytes received.
* Requires `fiber_database` 2.0.1 or later, its latest version.

## 2.0.1

* Requires `sqlite3` 3.9.4 or later, its latest version.

## 2.0.0

### Breaking changes

`MediaCache` and `NetworkMediaChanges`, two classes of static members only, are replaced by top-level functions of the same libraries:

| 1.x | 2.0.0 |
| --- | --- |
| `MediaCache.open()` | `openMediaCache()` |
| `MediaCache.inMemory()` | `openMediaCacheInMemory()` |
| `MediaCache.removals` | `mediaRemovals` |
| `NetworkMediaChanges.removals` | `mediaRemovals` |
| `NetworkMediaChanges.announce(removal)` | `announceMediaRemoval(removal)` |

`package:fiber_network_media/caching.dart` exports `openMediaCache`, `openMediaCacheInMemory` and `mediaRemovals`, but not `announceMediaRemoval`, which stays with the services in `package:fiber_network_media/fiber_network_media.dart`.

To migrate, replace each call of the left column by the one on its right:

```dart
// 1.x
final entries = await MediaCache.open();
MediaCache.removals.listen(forget);
NetworkMediaChanges.announce(MediaRemoval(deleted));

// 2.0.0
final entries = await openMediaCache();
mediaRemovals.listen(forget);
announceMediaRemoval(MediaRemoval(deleted));
```

### Other changes

* Requires `fiber_database` 2.0.0, its latest version. Its breaking changes leave the tables of this package and the code its builder writes unchanged.

## 1.0.7

* `MediaFileName.of` and `MediaKind.ofUrl` read the extension of a URL whose path is not valid UTF-8, such as `/%FF.png`, instead of throwing a `FormatException`.
* `MediaEviction.keepUnder` and `MediaEviction.purgeExpired` read past the media in use, so that more than 500 media in use no longer stop the budget and the expiry.

## 1.0.6

* Requires `fiber_database` 1.2.1 or later, its latest version.

## 1.0.5

* Requires `fiber_database` 1.1.3 or later, its latest version.

## 1.0.4

* Requires `fiber_database` 1.1.2 or later, its latest version.

## 1.0.3

* Requires `fiber_database` 1.1.1 and `path_provider` 2.1.7 or later, their latest versions.

## 1.0.2

* Requires `fiber_database` 1.1.0 or later, its latest version.

## 1.0.1

* Requires `fiber_database` 1.0.1, `clock` 1.1.3, `crypto` 3.0.8 and `meta` 1.19.0 or later, their latest versions.

## 1.0.0

* Adds `MediaEntries`, the entries of the media fetched from the network, kept in one table of the encrypted database for every `MediaKind`: `image`, `video`, `audio`, `document` and `other`.
* Finds, saves, marks as used, deletes and clears entries, and lists the expired ones, the least recently used ones, their files, and the `count`, `totalBytes` and `MediaUsage` of each kind.
* Adds `MediaEntry`, with the type, the file, the size, the `ETag` and `Last-Modified` of a medium, its times, the facts of its kind (`width`, `height`, `blurHash`, `duration`, `bitRate`, `channelCount`, `sampleRate`) and `MediaExtras` for any other fact.
* Adds `MediaKind.of`, `MediaKind.ofMimeType` and `MediaKind.ofUrl`, which read the kind from the `Content-Type` or from the extension of the URL.
* Adds `MediaKey.of`, the SHA-256 of a URL, and `MediaFileName.of`, the name of its file with the extension of its type.
* Adds `MediaFiles` in `package:fiber_network_media/files.dart`, which streams the bytes to the disk through a partial file, resumes after the bytes already written, and reads a range back.
* Adds `MediaFiles.ofKind` and `MediaFiles.folderOf`, the folder of each kind in the cache folder of the app, shared by the app and the services.
* Adds `MediaEviction`, which purges the expired media, sweeps the files no entry holds and keeps one kind, or every kind, under a budget, sparing the media in use.
* Adds `NetworkMediaChanges` and `MediaRemoval`, which tell the app what the services deleted.
* Adds `MediaStorageException` and `MediaStorageErrorCode`, thrown when the folder cannot be created or a file cannot be written.
* Adds `MediaEntries.inMemory` for tests.
* Adds `package:fiber_network_media/caching.dart` for a cache of the app: `MediaCache.open`, `MediaCache.inMemory` and `MediaCache.removals`, and `MediaCacheEntries`, which finds, stores, marks as used and evicts its own media, without the measures and the announcements of the services.
