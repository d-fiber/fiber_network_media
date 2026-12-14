// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'package:fiber_network_media/fiber_network_media.dart';
import 'package:fiber_network_media_example/src/video.dart';
import 'package:fiber_network_media_example/src/video_download.dart';
import 'package:fiber_network_media_example/src/video_shelf.dart';
import 'package:material_ui/material_ui.dart';

final class ShelfPage extends StatefulWidget {
  final VideoShelf shelf;

  final List<Video> catalog;

  final VideoDownload download;

  const ShelfPage({required this.shelf, required this.catalog, required this.download, super.key});

  @override
  State<ShelfPage> createState() => _ShelfPageState();
}

final class _ShelfPageState extends State<ShelfPage> {
  final List<Uri> _saving = [];

  Future<void> _save(Video video) async {
    setState(() => _saving.add(video.url));
    try {
      await widget.shelf.save(video: video, mimeType: 'video/mp4', bytes: widget.download(video.url));
    } finally {
      if (mounted) setState(() => _saving.remove(video.url));
    }
  }

  void _play(Video video) {
    setState(() => widget.shelf.play(video.url));
  }

  @override
  Widget build(BuildContext context) {
    final saved = <Uri, MediaEntry>{for (final entry in widget.shelf.saved()) entry.uri: entry};
    return Scaffold(
      appBar: AppBar(title: const Text('Offline videos')),
      body: ListView(
        children: [
          for (final video in widget.catalog)
            ListTile(
              title: Text(video.title),
              subtitle: Text(switch (saved[video.url]) {
                final entry? when widget.shelf.playing == video.url => 'Playing, ${entry.byteSize} bytes',
                final entry? => 'Saved, ${entry.byteSize} bytes',
                null => 'Not saved',
              }),
              trailing: _saving.contains(video.url)
                  ? const CircularProgressIndicator()
                  : saved.containsKey(video.url)
                  ? IconButton(
                      tooltip: 'Play ${video.title}',
                      icon: const Icon(Icons.play_arrow),
                      onPressed: () => _play(video),
                    )
                  : IconButton(
                      tooltip: 'Save ${video.title}',
                      icon: const Icon(Icons.download),
                      onPressed: () => _save(video),
                    ),
            ),
          ListTile(title: Text('${widget.shelf.totalBytes} of ${widget.shelf.maxBytes} bytes')),
        ],
      ),
    );
  }
}
