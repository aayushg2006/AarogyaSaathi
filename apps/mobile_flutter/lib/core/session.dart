import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'strings.dart';

const _storage = FlutterSecureStorage();
const _langKey = 'app_lang';

/// Language chosen on this device (null on first launch).
Future<AppLang?> loadSavedLang() async {
  try {
    final code = await _storage.read(key: _langKey);
    return AppLang.values.where((l) => l.code == code).firstOrNull;
  } catch (_) {
    return null; // storage unavailable (e.g. private browsing): ask again
  }
}

Future<void> saveLang(AppLang lang) async {
  try {
    await _storage.write(key: _langKey, value: lang.code);
  } catch (_) {}
}

/// Where the router should send the user. Demo mode (no Supabase config)
/// skips sign-in entirely and shows sample data.
enum GateState { demo, loading, needsLanguage, signedOut, needsProfile, ready }

/// Listens to Supabase auth and decides which part of the app is reachable.
/// The router uses it as `refreshListenable`.
class SessionGate extends ChangeNotifier {
  SessionGate({required bool languageChosen})
    : _languageChosen = languageChosen {
    if (!AppConfig.hasSupabase) {
      _state = GateState.demo;
      return;
    }
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen(
      (_) => refresh(),
    );
    refresh();
  }

  StreamSubscription<AuthState>? _sub;
  bool _languageChosen;
  GateState _state = GateState.loading;

  GateState get state => _state;

  void languageChosen() {
    _languageChosen = true;
    refresh();
  }

  /// Re-reads the session and whether the profile is complete.
  Future<void> refresh() async {
    if (!AppConfig.hasSupabase) return;
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;
    GateState next;
    if (!_languageChosen) {
      next = GateState.needsLanguage;
    } else if (user == null) {
      next = GateState.signedOut;
    } else {
      try {
        final row = await client
            .from('profiles')
            .select('onboarded_at')
            .eq('id', user.id)
            .maybeSingle();
        next = row?['onboarded_at'] == null
            ? GateState.needsProfile
            : GateState.ready;
      } catch (_) {
        // Offline or schema not migrated yet: let the user fill the profile again.
        next = GateState.needsProfile;
      }
    }
    if (next != _state) {
      _state = next;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
