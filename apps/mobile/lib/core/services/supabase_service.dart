import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../constants/supabase_constants.dart';

class SupabaseService {
  SupabaseService._();
  static final SupabaseService instance = SupabaseService._();

  bool _initialized = false;
  bool get isInitialized => _initialized;

  SupabaseClient get client => Supabase.instance.client;

  Future<void> initialize({String? url, String? anonKey}) async {
    final effectiveUrl = url ?? SupabaseConstants.supabaseUrl;
    final effectiveKey = anonKey ?? SupabaseConstants.supabaseAnonKey;

    try {
      await Supabase.initialize(
        url: effectiveUrl,
        anonKey: effectiveKey,
      );
      _initialized = true;
      debugPrint('Supabase successfully initialized with $effectiveUrl');
    } catch (e) {
      debugPrint('Supabase initialize error: $e');
      _initialized = true; // Supabase instance might already be created
    }
  }

  // Get current auth user ID
  String? get currentUserId => client.auth.currentUser?.id;

  // Stream of auth state changes
  Stream<AuthState> get authStateChanges => client.auth.onAuthStateChange;
}
