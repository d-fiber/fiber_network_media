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

import 'package:fiber_app_network_media/fiber_app_network_media.dart';
import 'package:material_ui/material_ui.dart';

final Uri puffin = Uri.parse('https://flutter.github.io/assets-for-api-docs/assets/widgets/puffin.jpg');

final class DownloadOnDemand extends StatefulWidget {
  const DownloadOnDemand({super.key});

  @override
  State<DownloadOnDemand> createState() => _DownloadOnDemandState();
}

final class _DownloadOnDemandState extends State<DownloadOnDemand> {
  late final NetworkImageViewController _controller = NetworkImageViewController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      NetworkImageView(
        url: puffin,
        controller: _controller,
        isStartedAutomatically: false,
        height: 200,
        placeholder: const ColoredBox(color: Colors.black12),
      ),
      ValueListenableBuilder<ImageDownloadState>(
        valueListenable: _controller,
        builder: (context, state, _) => switch (state) {
          ImageDownloadIdle() || ImageDownloadCancelled() => FilledButton.icon(
            onPressed: _controller.start,
            icon: const Icon(Icons.download),
            label: const Text('Download'),
          ),
          ImageDownloadQueued() => const CircularProgressIndicator(),
          ImageDownloadRunning(:final progress) => IconButton.filled(
            tooltip: 'Pause',
            onPressed: _controller.pause,
            icon: CircularProgressIndicator(value: progress.fraction),
          ),
          ImageDownloadPaused() => FilledButton.icon(
            onPressed: _controller.resume,
            icon: const Icon(Icons.play_arrow),
            label: const Text('Resume'),
          ),
          ImageDownloadFailed(:final error) => FilledButton.icon(
            onPressed: _controller.retry,
            icon: const Icon(Icons.refresh),
            label: Text('Retry (${error.code.name})'),
          ),
          ImageDownloadCompleted(:final image) => Align(
            alignment: Alignment.bottomRight,
            child: Text('${image.width} x ${image.height}'),
          ),
        },
      ),
    ],
  );
}
