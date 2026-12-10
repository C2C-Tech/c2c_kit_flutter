import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Opens on the maintenance cloud login. That screen is the default route.
class MaintenanceHome extends StatefulWidget {
  const MaintenanceHome({super.key});

  @override
  State<MaintenanceHome> createState() => _MaintenanceHomeState();
}

class _MaintenanceHomeState extends State<MaintenanceHome> {
  AuthTokens? _tokens;
  String? _email;

  @override
  Widget build(BuildContext context) {
    final AuthTokens? tokens = _tokens;
    if (tokens == null) {
      return C2cMaintenanceLoginScreen(
        isDebugMode: kDebugMode,
        onLoggedIn: (AuthTokens next, String email) async {
          setState(() {
            _tokens = next;
            _email = email;
          });
        },
      );
    }

    final KitL10n l10n = KitL10n(KitL10n.defaultLocale);
    return Scaffold(
      backgroundColor: KitColors.background,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const C2cLogo(size: 72),
                  const SizedBox(height: 20),
                  Text(
                    l10n.signedIn,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: KitColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _email ?? '',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: KitColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomButton(
                    label: l10n.logOut,
                    isOutlined: true,
                    onPressed: () => setState(() {
                      _tokens = null;
                      _email = null;
                    }),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
