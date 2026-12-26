import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'gloo.dart';
import 'models.dart';
import 'screens/employee_screen.dart';
import 'screens/hrd_screen.dart';
import 'screens/login_screen.dart';
import 'store.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Gloo.load();
  final store = await AppStore.load();
  runApp(TetesApp(store: store));
}

class TetesApp extends StatelessWidget {
  const TetesApp({super.key, required this.store});

  final AppStore store;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Tetes',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final user = store.current;
            if (user == null) return LoginScreen(store: store);
            return user.role == Role.hrd
                ? HrdScreen(store: store)
                : EmployeeScreen(store: store, user: user);
          },
        ),
      ),
    );
  }
}
