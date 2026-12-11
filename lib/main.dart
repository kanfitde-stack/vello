import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'src/app.dart';
import 'src/data/ads.dart';
import 'src/data/auth_gateway.dart';
import 'src/data/rewards_repository.dart';
import 'src/state/app_state.dart';

/// The app talks to the Vello Supabase project by default (the publishable
/// key is meant to ship inside apps). Override with
///   --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
/// or run the in-memory demo backend with --dart-define=DEMO=true.
const _demo = bool.fromEnvironment('DEMO');
const _supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://bysglixtizymdgcxnuhl.supabase.co',
);
const _supabaseKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_vtLHU5H8HJXj2MAfS8RetA_wpaXMz2M',
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  RewardsRepository repo;
  AuthGateway? auth;
  AdService ads = FakeAdService();
  if (!_demo && _supabaseUrl.isNotEmpty && _supabaseKey.isNotEmpty) {
    await Supabase.initialize(
      url: _supabaseUrl,
      publishableKey: _supabaseKey,
      // The web version signs in with a link pasted from the email, which
      // only works with plain (non-PKCE) tokens.
      authOptions: const FlutterAuthClientOptions(
        authFlowType: kIsWeb ? AuthFlowType.implicit : AuthFlowType.pkce,
      ),
    ).timeout(const Duration(seconds: 10));
    final db = Supabase.instance.client;
    repo = SupabaseRewardsRepository(db);
    auth = SupabaseAuthGateway(db);
    if (!kIsWeb) {
      // Never block the first frame on the ads SDK (it waits for the network).
      unawaited(AdMobService.init().catchError((Object _) => null));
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
  try {
    // No network on launch must not keep the app on the splash screen.
    await state.refresh().timeout(const Duration(seconds: 8));
  } catch (e) {
    debugPrint('startup refresh failed: $e');
  }
  runApp(VelloApp(state: state));
}
