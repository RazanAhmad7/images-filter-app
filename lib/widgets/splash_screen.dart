import 'dart:async';

import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';

import '../services/filter_preloader.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onReady});

  final VoidCallback onReady;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _startLoading();
  }

  Future<void> _startLoading() async {
    final List<Future<void>> tasks = <Future<void>>[
      // Minimum splash duration for perceived responsiveness
      Future<void>.delayed(const Duration(seconds: 2)),
      // Warm-up filters in background
      FilterPreloader.instance.warmUp(),
    ];

    try {
      await Future.wait(tasks);
      if (!mounted) return;
      widget.onReady();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('loading.error'.tr())),
      );
      // Proceed anyway to avoid blocking the user permanently
      widget.onReady();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [scheme.surface, scheme.surfaceContainerHighest],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 64, color: scheme.primary),
            const SizedBox(height: 16),
            Text(
              'app.title'.tr(),
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            FadeTransition(
              opacity: CurvedAnimation(
                parent: _controller,
                curve: Curves.easeInOut,
              ),
              child: Text(
                'loading.filters'.tr(),
                style: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.copyWith(color: scheme.primary),
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(
              width: 180,
              child: LinearProgressIndicator(minHeight: 6),
            ),
          ],
        ),
      ),
    );
  }
}
