import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hugeicons/hugeicons.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr/qr.dart';

import '../api.dart' as api;
import '../blend_code.dart';
import '../library.dart';
import '../theme.dart';
import 'collection_page.dart';

/// One playlist for two people. Their tastes meet through a code, so nobody
/// needs an account.
class BlendPage extends StatelessWidget {
  const BlendPage({super.key});

  void _use(BuildContext context, String? text) {
    if (text == null) return;
    final theirs = readBlendCode(text);
    if (theirs == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That isn’t a TuneIQ blend code')),
      );
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionPage(
          title: 'Your blend',
          load: () => api.blend(library.taste, theirs),
        ),
      ),
    );
  }

  Future<void> _scan(BuildContext context) async {
    final text = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const _ScanPage()),
    );
    if (context.mounted) _use(context, text);
  }

  Future<void> _paste(BuildContext context) async {
    final copied = await Clipboard.getData(Clipboard.kTextPlain);
    if (context.mounted) _use(context, copied?.text ?? '');
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final code = blendCode(library.taste);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: 'Close',
          onPressed: () => Navigator.pop(context),
          icon: HugeIcon(
            icon: HugeIcons.strokeRoundedCancel01,
            color: colors.onSurface,
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          children: [
            Text('Blend with a friend', style: display(33)),
            const SizedBox(height: 10),
            Text(
              'One of you scans the other’s code and gets a playlist you '
              'should both like.',
              style: TextStyle(
                fontSize: 16,
                height: 1.4,
                color: colors.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            Center(
              child: Container(
                constraints: const BoxConstraints(maxWidth: 320),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  // Scanners need dark on light, in dark mode too.
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(28),
                ),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: Semantics(
                    label: 'Your blend code',
                    image: true,
                    child: CustomPaint(painter: _CodePainter(code)),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 28),
            FilledButton.icon(
              onPressed: () => _scan(context),
              icon: HugeIcon(
                icon: HugeIcons.strokeRoundedQrCode,
                color: colors.onPrimary,
                size: 22,
              ),
              label: const Text('Scan a friend’s code'),
            ),
            const SizedBox(height: 12),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: code));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Copied. Send it to your friend.'),
                        ),
                      );
                    },
                    child: const Text('Copy mine'),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _paste(context),
                    child: const Text('Paste theirs'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Text(
              'The code holds a few artists you judged and nothing about you.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: colors.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Round dots, with the corners scanners look for drawn as records.
class _CodePainter extends CustomPainter {
  final String code;

  const _CodePainter(this.code);

  static const _ink = Color(0xFF1C1D20);

  @override
  void paint(Canvas canvas, Size size) {
    final image = QrImage(
      QrCode.fromData(data: code, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    final n = image.moduleCount, cell = size.width / n;
    final ink = Paint()..color = _ink;
    bool corner(int row, int col) =>
        (row < 7 && (col < 7 || col >= n - 7)) || (row >= n - 7 && col < 7);
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (corner(row, col) || !image.isDark(row, col)) continue;
        canvas.drawCircle(
          Offset((col + 0.5) * cell, (row + 0.5) * cell),
          cell * 0.46,
          ink,
        );
      }
    }
    for (final (col, row) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      final box = Rect.fromLTWH(col * cell, row * cell, cell * 7, cell * 7);
      canvas
        ..drawRRect(
          RRect.fromRectAndRadius(
            box.deflate(cell / 2),
            Radius.circular(cell * 2),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell
            ..color = _ink,
        )
        ..drawCircle(box.center, cell * 1.6, ink);
    }
  }

  @override
  bool shouldRepaint(_CodePainter old) => old.code != code;
}

class _ScanPage extends StatefulWidget {
  const _ScanPage();

  @override
  State<_ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<_ScanPage> {
  bool _done = false;

  void _found(BarcodeCapture capture) {
    final text = capture.barcodes.firstOrNull?.rawValue;
    if (_done || text == null) return;
    _done = true;
    HapticFeedback.mediumImpact();
    Navigator.pop(context, text);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Stack(
      fit: StackFit.expand,
      children: [
        MobileScanner(
          onDetect: _found,
          errorBuilder: (_, error) => Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Text(
                error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'TuneIQ may not use the camera. Allow it in your '
                          'phone’s settings, or paste the code instead.'
                    : 'The camera won’t start. Paste the code instead.',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, color: Colors.white),
              ),
            ),
          ),
        ),
        Center(
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              border: Border.all(color: gold, width: 4),
              borderRadius: BorderRadius.circular(32),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: IconButton(
                tooltip: 'Close',
                onPressed: () => Navigator.pop(context),
                style: IconButton.styleFrom(
                  backgroundColor: const Color(0xCC1C1D20),
                  fixedSize: const Size.square(48),
                ),
                icon: const HugeIcon(
                  icon: HugeIcons.strokeRoundedCancel01,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
