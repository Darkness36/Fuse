import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'screens.dart';
import 'store.dart';
import 'ui.dart';

const supaUrl = 'https://zrwrbqxpmbaykfxwzsgj.supabase.co';
const supaAnonKey =
    'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inpyd3JicXhwbWJheWtmeHd6c2dqIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTc3ODEzMjAsImV4cCI6MjExMzM1NzMyMH0.bJKLd7RYZwgSdXOBqsDlYC7uEnMfp_k5TMLUy5DZYl0';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.bg,
  ));
  await Supabase.initialize(url: supaUrl, anonKey: supaAnonKey);
  final store = Store();
  await store.init();
  runApp(FuseApp(store: store));
}

class FuseApp extends StatefulWidget {
  const FuseApp({super.key, required this.store});
  final Store store;
  @override
  State<FuseApp> createState() => _FuseAppState();
}

class _FuseAppState extends State<FuseApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) widget.store.lock();
    if (state == AppLifecycleState.resumed) widget.store.onResume();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fuse',
      debugShowCheckedModeBanner: false,
      theme: fuseTheme(),
      home: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final s = widget.store;
          final playing = s.game != null && s.view == 'home';
          if (playing) {
            WakelockPlus.enable();
          } else {
            WakelockPlus.disable();
          }
          return Root(store: s);
        },
      ),
    );
  }
}
