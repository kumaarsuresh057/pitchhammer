import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'screens/home_screen.dart';
import 'services/firebase_bootstrap.dart';
import 'state/auction_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.surface,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Gracefully initializes Firebase when google-services.json is present;
  // otherwise runs seamlessly in Local Test Mode without crashing.
  await FirebaseBootstrap.initializeSafely();

  final controller = AuctionController();
  await controller.initialize();

  runApp(
    ChangeNotifierProvider<AuctionController>.value(
      value: controller,
      child: const PitchHammerApp(),
    ),
  );
}

class PitchHammerApp extends StatelessWidget {
  const PitchHammerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PitchHammer',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      home: const HomeScreen(),
    );
  }
}
