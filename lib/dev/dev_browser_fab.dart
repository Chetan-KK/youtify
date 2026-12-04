import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Isolated Dev-only button & modal to inspect the background WebView.
/// Delete this file and its single usage in `YoutifyShell` to remove cleanly.
class DevBrowserButton extends StatelessWidget {
  const DevBrowserButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingActionButton.small(
    heroTag: 'dev_browser_fab',
    backgroundColor: const Color(0xff1ed760),
    foregroundColor: const Color(0xff121212),
    tooltip: 'Dev Browser View',
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xff181818),
      builder: (_) => const _DevBrowserSheet(),
    ),
    child: const Icon(Icons.bug_report),
  );
}

class _DevBrowserSheet extends StatefulWidget {
  const _DevBrowserSheet();

  @override
  State<_DevBrowserSheet> createState() => _DevBrowserSheetState();
}

class _DevBrowserSheetState extends State<_DevBrowserSheet> {
  static const _channel = MethodChannel('youtify/bg_service');

  Timer? _timer;
  Uint8List? _png;
  String _url = 'Not loaded yet';
  String _title = '-';
  String _info = '-';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>(
        'getDebugSnapshot',
      );
      if (!mounted || res == null) return;
      setState(() {
        _url = res['url'] as String? ?? 'No URL';
        _title = res['title'] as String? ?? '-';
        _info = res['info'] as String? ?? '-';
        final rawPng = res['png'];
        if (rawPng is Uint8List) _png = rawPng;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _info = 'Error: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.bug_report, color: Color(0xff1ed760)),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Dev: Background Browser',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'URL: $_url',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xffb3b3b3)),
          ),
          const SizedBox(height: 4),
          Text(
            'Title: $_title',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xffb3b3b3)),
          ),
          const SizedBox(height: 4),
          Text(
            'Player: $_info',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xff1ed760)),
          ),
          const SizedBox(height: 12),
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xff333333)),
              ),
              clipBehavior: Clip.antiAlias,
              child: _png != null
                  ? Image.memory(
                      _png!,
                      fit: BoxFit.contain,
                      gaplessPlayback: true,
                    )
                  : Center(
                      child: Text(
                        _loading
                            ? 'Loading snapshot...'
                            : 'No page rendered yet',
                        style: const TextStyle(color: Color(0xffb3b3b3)),
                      ),
                    ),
            ),
          ),
        ],
      ),
    ),
  );
}
