import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/logo.dart';

/// Starts as the system's splash screen, the same logo in the same place, then
/// turns the record once under the tonearm.
class SplashPage extends StatefulWidget {
  /// What the next page needs. The splash waits for it, but not for long.
  final Future<void> Function() prepare;
  final VoidCallback onDone;

  const SplashPage({super.key, required this.prepare, required this.onDone});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final _turn = CurvedAnimation(
    parent: _time,
    curve: const Interval(0, 0.7, curve: Curves.easeInOutCubic),
  );
  late final _name = CurvedAnimation(
    parent: _time,
    curve: const Interval(0.45, 0.8, curve: Curves.easeOutCubic),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ready = widget.prepare().timeout(
        const Duration(seconds: 4),
        onTimeout: () {},
      );
      if (!MediaQuery.disableAnimationsOf(context)) {
        await _time.forward().orCancel.onError<TickerCanceled>((_, _) {});
      }
      await ready;
      if (mounted) widget.onDone();
    });
  }

  @override
  void dispose() {
    _turn.dispose();
    _name.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: AnimatedBuilder(
      animation: _time,
      builder: (context, _) => Stack(
        alignment: Alignment.center,
        children: [
          // The logo's size in `drawable/logo_splash.xml`.
          Center(child: Logo(size: 121, turn: _turn.value)),
          Center(
            child: Transform.translate(
              offset: Offset(0, 104 + 16 * (1 - _name.value)),
              child: Opacity(
                opacity: _name.value,
                child: Text('TuneIQ', style: display(30)),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
