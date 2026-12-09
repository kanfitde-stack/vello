import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/app.dart';
import 'src/data/ads.dart';
import 'src/data/auth_gateway.dart';
import 'src/data/rewards_repository.dart';
import 'src/state/app_state.dart';

/// Pass the backend at build time:
///   flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
/// Without them the app runs in demo mode with an in-memory backend.
const _supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const _supabaseKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  RewardsRepository repo;
  AuthGateway? auth;
  AdService ads = FakeAdService();
  if (_supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    await Supabase.initialize(url: _supabaseUrl, publishableKey: _supabaseKey);
    final db = Supabase.instance.client;
    repo = SupabaseRewardsRepository(db);
    auth = SupabaseAuthGateway(db);
    if (!kIsWeb) {
      await AdMobService.init();
      ads = AdMobService();
    }
  } else {
    repo = DemoRewardsRepository();
  }

  final state = AppState(
    repo,
    prefs: await SharedPreferences.getInstance(),
    auth: auth,
    ads: ads,
  );
  await state.refresh();
  runApp(VelloApp(state: state));
}
