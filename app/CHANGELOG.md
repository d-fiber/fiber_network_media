## 2.2.1

* The last uses of a frame are written once per image in one pass over the uses, where each use was checked against every key before it. A frame that draws the same few images thousands of times no longer slows its write down quadratically. The keys written and their order are unchanged.

## 2.2.0

* Requires `fiber_network_media` 3.0.0, `fiber_observable` 4.0.0 and `fiber_parity` 3.0.0 or later, their latest versions. The public API of this package is unchanged.
* The cache reads its entries through the selectors of `fiber_network_media` 3.0.0: `entries.key(key).get()`, `entries.keys(keys).markUsed(at)`, `entries.kind(MediaKind.image).delete()` and `entries.all.fileNames()`. It builds them with `MediaCacheEntries()` and awaits their `initialize` when the first image is asked, and awaits their `dispose` when the cache is disposed.
* `startNetworkImageCacheForTest` builds the entries with `MediaCacheEntries()` and `initialize(isInMemory: true)`.
* The equality and the `toString` of `CachedImage`, `DownloadProgress`, `ImageLocation`, the `ImageDownloadState` values, `CachedImageProvider` and `BlurHashImage` are unchanged by `fiber_parity` 3.0.0, except that a text holding a quote, a backslash or a control character, such as a URL, is printed escaped.
* The analyzer runs the naming rules of `fiber_lint` on the package.

## 2.1.1

* A `Retry-After` count of seconds past what a `Duration` holds gives the longest wait, where it overflowed to a negative one that made a retry start at once.
* A ttl whose expiry would come after the last date a `DateTime` holds is refused with the code `invalidOptions`, by `configure` and by `image`, before any download. It used to download and write the image, then throw a raw `RangeError`, or, for the largest `Duration`, wrap to an expiry in the past.
* The doc of `NetworkImageCacheOptions.headers` says that the headers go to every image host, and that a redirect to another origin drops only `Authorization`.
* Requires `fiber_network_media` 2.0.2 or later, its latest version.

## 2.1.0

* Requires `fiber_network_media` 2.0.0, `fiber_observable` 3.0.4 and `fiber_parity` 2.0.0 or later, their latest versions.
* The equality of `CachedImage`, `DownloadProgress`, `ImageLocation`, the `ImageDownloadState` values, `CachedImageProvider` and `BlurHashImage` is unchanged by `fiber_parity` 2.0.0. Its new rules only touch an `int` compared with a `double` past 2^53 and maps keyed by NaN, and none of these classes compares such values: each field keeps a single type, and none is a map.

## 2.0.0

* **Breaking:** `NetworkImageErrorCode` has a new value, `tooLarge`.
* **Breaking:** `BlurHash.isValid` also checks that each component is in its range. A hash out of range, such as `00~~~~`, is no longer drawn, and a server that sends one through `blurHashHeader` gets a computed blurhash instead of a crash of every placeholder.
* A resume whose 206 stops before the last byte of the image, holds another size, or announces another length downloads the whole image again, instead of keeping a truncated image as whole.
* `NetworkImageCacheOptions.maxImageBytes` stops a download larger than a limit with the code `tooLarge`, and `NetworkImageCacheOptions.totalTimeout` stops a download longer than a limit with the code `timeout`. Both are off by default.
* The decoded images the services delete are followed by the running cache, and no longer after it was disposed.

## 1.1.1

* Requires `fiber_network_media` 1.0.6 and `fiber_observable` 3.0.1 or later, their latest versions.

## 1.1.0

* Requires `fiber_observable` 3.0.0 or later, its latest version.

## 1.0.4

* Requires `fiber_network_media` 1.0.5 or later, its latest version.

## 1.0.3

* Requires `fiber_network_media` 1.0.4 and `fiber_observable` 2.1.0 or later, their latest versions.

## 1.0.2

* Requires `fiber_observable` 2.0.0 or later, its latest version, where the read-only view of an observable is `observable()`.

## 1.0.1

* Requires `fiber_network_media` 1.0.1, `fiber_observable` 1.0.1, `fiber_parity` 1.0.1, `clock` 1.1.3, `http` 1.7.0, `http_parser` 4.1.3 and `meta` 1.19.0 or later, their latest versions.

## 1.0.0

* Adds `NetworkImageView`, which draws the image of a URL with its blurhash or a `placeholder` while it loads, fades it in, sizes a missing side from the stored ratio, decodes at `cacheWidth` or `cacheHeight`, and draws `errorBuilder` on a failure.
* Adds `CachedImageProvider`, the image provider of a cached image for an `Image`, a `DecorationImage` or `precacheImage`, and `BlurHashImage`, which draws a blurhash alone.
* Adds `NetworkImageCache`, which downloads each `http` or `https` image once, keeps it on the device for its time to live, asks the server again with `If-None-Match` and `If-Modified-Since` once it expired, and gives it with `image`, `peek`, `progressOf`, `remove` and `clear`.
* Adds `NetworkImageCache.configure` and `NetworkImageCacheOptions`: `ttl` (30 days), `maxBytes` (500000000), `maxConcurrentDownloads` (6), `timeout` (30 seconds), `headers` and `blurHashHeader`.
* Evicts the expired images, the files no entry holds and the images used least recently over `maxBytes`, sparing the images in use, and leaves the media of other kinds alone.
* Computes the size and the `BlurHash` of each image away from the UI thread, or keeps the blurhash the caller or the server gives.
* Adds `NetworkImageViewController`, which starts, pauses, resumes, cancels and retries the image of a `NetworkImageView` with `isStartedAutomatically: false`, and follows its `status`, `progress`, `image`, `error` and `isAttached`.
* Adds `ImageDownloadController`, the same calls for one URL without a widget, plus `lookUp`, and the sealed `ImageDownloadState` with its `ImageDownloadStatus` and `DownloadProgress`.
* Resumes a paused download from the bytes kept, with `Range` and `If-Range`, when the server allows it, and shares one download between the widgets and controllers of a URL.
* Drops the decoded images the services delete through `fiber_services_network_media`, so they download again the next time they are drawn.
* Keeps the bytes in the HTTP cache of the browser on the web, and only the size, the blurhash and the time to live in the database.
* Adds `NetworkImageException` and `NetworkImageErrorCode`, with the `retryAfter` a server asks after a 429 or a 503.
* Adds `ImageCancellation`, which lets a caller of `image` give up waiting.
* Adds `startNetworkImageCacheForTest` in `package:fiber_app_network_media/testing.dart`.
