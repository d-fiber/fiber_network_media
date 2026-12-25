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
