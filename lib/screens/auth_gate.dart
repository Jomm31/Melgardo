// lib/screens/auth_gate.dart

import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'admin/admin_dashboard_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';

/// Routes between Login and Home based on auth state.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();

    if (auth.isInitializing) return const _Splash();

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      child: !auth.isSignedIn
          ? const LoginScreen(key: ValueKey('login'))
          // The store owner (admin login) lands on the dashboard; customers
          // never get a route to it.
          : auth.isAdmin
          ? AdminDashboardScreen(key: ValueKey('admin-${auth.uid}'))
          : HomeScreen(key: ValueKey(auth.uid)),
    );
  }
}

class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'M E L G A R D O',
              style: GoogleFonts.playfairDisplay(
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: AppColors.black,
                letterSpacing: 6,
              ),
            ),
            const SizedBox(height: 20),
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
