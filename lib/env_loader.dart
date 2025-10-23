import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EnvLoader {
  static bool _initialized = false;

  static Future<bool> ensureInitialized() async {
    if (_initialized) return true;
    await dotenv.load(fileName: ".env");
    final url = dotenv.env['SUPABASE_URL'];
    final anonKey = dotenv.env['SUPABASE_ANON_KEY'];
    final ready = url != null && url.isNotEmpty && anonKey != null && anonKey.isNotEmpty;
    if (ready) {
      await Supabase.initialize(url: url!, anonKey: anonKey!);
      _initialized = true;
    }
    return ready;
  }
}