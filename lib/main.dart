import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'config.dart';
import 'screens/homes.dart';
import 'screens/login_screen.dart';
import 'utils.dart';

final navKey = GlobalKey<NavigatorState>();
final appColor = ValueNotifier<Color>(AppConfig.fallbackColor);

void applySchoolColor() {
  appColor.value = hexColor(asStr(Api.school?['color']), AppConfig.fallbackColor);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  applySchoolColor();
  Api.onSessionExpired = () {
    navKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen(expired: true)),
      (route) => false,
    );
  };
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
  runApp(const SchoolApp());
}

ThemeData buildTheme(Color color) {
  final scheme = ColorScheme.fromSeed(seedColor: color, primary: color);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: const Color(0xFFF4F6FA),
    appBarTheme: AppBarTheme(
      backgroundColor: color,
      foregroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Colors.white),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(backgroundColor: color, foregroundColor: Colors.white),
  );
}

class SchoolApp extends StatelessWidget {
  const SchoolApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Color>(
      valueListenable: appColor,
      builder: (context, color, _) => MaterialApp(
        navigatorKey: navKey,
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(color),
        home: Api.isLoggedIn ? const HomeScreen() : const LoginScreen(),
      ),
    );
  }
}
