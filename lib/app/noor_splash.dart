import 'package:flutter/material.dart';

import '../features/more/presentation/onboarding_widgets.dart';

/// First Flutter frame. It is drawn before the databases are opened, needs no
/// providers, preferences, assets or network, and is replaced by the real app
/// as soon as startup work is done. It adds no delay of its own.
class NoorSplash extends StatelessWidget {
  const NoorSplash({super.key});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Material(
        color: OnbColors.emerald,
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    builder: (context, t, child) => Opacity(
                      opacity: t,
                      child: Transform.scale(
                        scale: 0.92 + 0.08 * t,
                        child: child,
                      ),
                    ),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        NoorLogoMark(size: 124),
                        SizedBox(height: 22),
                        Text(
                          'Noor',
                          style: TextStyle(
                            color: OnbColors.goldLight,
                            fontSize: 30,
                            letterSpacing: 4,
                            fontWeight: FontWeight.w300,
                            fontFamily: 'serif',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'A companion for your Quran journey',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: .85),
                        fontSize: 14,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 1,
                      color: OnbColors.gold.withValues(alpha: .7),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Works offline · Private by design',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: OnbColors.goldLight.withValues(alpha: .75),
                        fontSize: 12,
                        letterSpacing: .4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
