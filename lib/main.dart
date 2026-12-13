import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'data/auth_store.dart';
import 'data/settings_store.dart';
import 'services/session_storage.dart';
import 'data/favorites_store.dart';
import 'services/favorites_api.dart';
import 'services/supabase_config.dart';

import 'data/l10n.dart';
import 'router.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  if (isSupabaseConfigured) {
    final storage = SessionStorage(supabaseUrl);
    await Supabase.initialize(
      authOptions: FlutterAuthClientOptions(localStorage: storage),
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
    final client = Supabase.instance.client;
    SettingsStore.instance.bindLoginStorage(
      storage.enabled,
      (value) => storage.setEnabled(value, () {
        final current = client.auth.currentSession;
        return current == null ? null : jsonEncode(current.toJson());
      }),
    );
    FavoritesStore.instance = FavoritesStore(SupabaseFavoritesApi(client));
    AuthStore.instance = AuthStore(client: client);
  }
  runApp(const KainaraApp());
}

class KainaraApp extends StatelessWidget {
  const KainaraApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: L10n.instance,
      builder: (context, _) => MaterialApp.router(
        key: ValueKey(L10n.instance.lang),
        title: 'KAINARA',
        theme: AppTheme.light,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
