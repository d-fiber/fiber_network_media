## 2.0.2

* `MediaFiles.write` runs two writes of one name one after the other, so the file holds the bytes of one of them instead of a mix of both.
* `MediaFiles.write` answers the size of the file on the disk. A resume from an offset whose partial file is gone or shorter used to answer the offset plus the bytes received.
* `MediaExtrasConverter` keeps the extras that share a name, as a JSON list of `[name, value]` pairs; extras of distinct names are still stored as a JSON object. `fromSql` throws a `FormatException` for a column that is neither, where it threw a `TypeError`.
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
