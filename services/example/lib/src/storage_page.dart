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

import 'package:fiber_services_network_media_example/src/storage_settings.dart';
import 'package:material_ui/material_ui.dart';

final class StoragePage extends StatefulWidget {
  final StorageSettings settings;

  const StoragePage({required this.settings, super.key});

  @override
  State<StoragePage> createState() => _StoragePageState();
}

final class _StoragePageState extends State<StoragePage> {
  bool _isBusy = false;

  Future<void> _run(Future<void> Function() deletion) async {
    setState(() => _isBusy = true);
    try {
      await deletion();
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.settings;
    return Scaffold(
      appBar: AppBar(title: const Text('Storage')),
      body: ListView(
        children: [
          ListTile(title: Text('${settings.totalBytes} bytes in all')),
          for (final usage in settings.usage())
            ListTile(
              title: Text(usage.kind.name),
              subtitle: Text('${usage.count} files, ${usage.bytes} bytes'),
              trailing: IconButton(
                tooltip: 'Clear ${usage.kind.name}',
                icon: const Icon(Icons.delete_outline),
                onPressed: _isBusy ? null : () => _run(() => settings.clear(kind: usage.kind)),
              ),
            ),
          const Divider(),
          for (final media in settings.largest())
            ListTile(
              title: Text(media.url.pathSegments.last),
              subtitle: Text('${media.byteSize} bytes'),
              trailing: IconButton(
                tooltip: 'Remove ${media.url.pathSegments.last}',
                icon: const Icon(Icons.close),
                onPressed: _isBusy ? null : () => _run(() => settings.remove(media.url)),
              ),
            ),
          OverflowBar(
            alignment: MainAxisAlignment.center,
            children: [
              OutlinedButton(onPressed: _isBusy ? null : () => _run(settings.trim), child: const Text('Trim')),
              FilledButton(onPressed: _isBusy ? null : () => _run(settings.clear), child: const Text('Clear all')),
            ],
          ),
        ],
      ),
    );
  }
}
