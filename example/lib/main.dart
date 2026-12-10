import 'package:c2c_kit_flutter/c2c_kit_flutter.dart';
import 'package:flutter/material.dart';

import 'maintenance_home.dart';

void main() {
  runApp(const ExampleApp());
}

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Handwerker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Poppins',
        colorScheme: ColorScheme.fromSeed(seedColor: KitColors.primary),
        scaffoldBackgroundColor: KitColors.background,
      ),
      home: const MaintenanceHome(),
    );
  }
}
