import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';
import 'package:flutter/material.dart';

import 'app_harness_screen.dart';

/// Pick which host product to preview kit screens as.
class AppPickerScreen extends StatelessWidget {
  const AppPickerScreen({super.key});

  static const Locale _locale = Locale('en');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KitColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 32),
              children: [
                const C2cLogo(size: 72),
                const SizedBox(height: 20),
                const Text(
                  'C2C Kit',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    color: KitColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Select an app to open login, sign-up, and other kit screens the same way that product would.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: KitColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 28),
                for (final C2cApp app in C2cApp.values) ...[
                  _AppTile(
                    app: app,
                    locale: _locale,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => AppHarnessScreen(app: app),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.locale,
    required this.onTap,
  });

  final C2cApp app;
  final Locale locale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KitColors.white,
      borderRadius: BorderRadius.circular(AppDimensions.radius16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppDimensions.radius16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppDimensions.radius16),
            border: Border.all(
              color: KitColors.primary.withValues(alpha: 0.10),
            ),
          ),
          child: Row(
            children: [
              C2cAppLogo(app: app, size: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: KitColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      app.punchLine(locale),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: KitColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Application-ID: ${app.applicationId}',
                      style: TextStyle(
                        fontSize: 12,
                        color: KitColors.primary.withValues(alpha: 0.85),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: KitColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
