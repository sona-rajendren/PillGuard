import 'package:flutter/material.dart';

import 'api.dart';
import 'data.dart';
import 'notifications.dart';
import 'screens/lock_gate.dart';
import 'screens/login.dart';
import 'screens/monitor_home.dart';
import 'screens/patient_home.dart';
import 'ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? startupMessage;
  try {
    await Api.load();
  } catch (_) {
    startupMessage = 'Your saved session could not be opened. Sign in again or explore a demo.';
  }
  runApp(PillGuardApp(startupMessage: startupMessage));
}

class PillGuardApp extends StatelessWidget {
  const PillGuardApp({super.key, this.startupMessage});
  final String? startupMessage;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Json?>(
    valueListenable: Api.userN,
    builder: (_, user, __) => MaterialApp(
      key: ValueKey('${Api.demo}-${user?['_id']}'),
      title: 'PillGuard',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Roboto',
        colorScheme: ColorScheme.fromSeed(seedColor: teal)
            .copyWith(primary: teal, surface: canvas, onSurface: ink),
        scaffoldBackgroundColor: canvas,
        appBarTheme: const AppBarTheme(
          backgroundColor: canvas,
          foregroundColor: ink,
          centerTitle: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: line),
          ),
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: mint,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(60, 46)),
        ),
      ),
      builder: (_, child) => user != null && nativeMobile && !Api.demo
          ? LockGate(child: child!)
          : child!,
      home: user == null
          ? LoginScreen(startupMessage: startupMessage)
          : user['role'] == 'patient'
          ? const PatientHome()
          : const MonitorHome(),
    ),
  );
}
