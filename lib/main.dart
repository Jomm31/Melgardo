// lib/main.dart

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'providers/cart_provider.dart';
import 'screens/auth_gate.dart';
import 'services/auth_service.dart';
import 'services/firebase_bootstrap.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );

  // Safe init: if firebase_options.dart is still the placeholder the app runs
  // in Demo Mode instead of crashing.
  await FirebaseBootstrap.initialize();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProxyProvider<AuthService, CartProvider>(
          create: (_) => CartProvider(),
          update: (_, auth, cart) => cart!..attachUser(auth.uid),
        ),
      ],
      child: const MelgardoApp(),
    ),
  );
}

class MelgardoApp extends StatelessWidget {
  const MelgardoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MelgardoStyle',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const AuthGate(),
    );
  }
}
