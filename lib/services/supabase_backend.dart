// الربط الحقيقي بقاعدة بيانات Supabase (Postgres + Auth + Realtime + Edge Functions).
// بيتفعّل لوحده لما تمرّر SUPABASE_URL و SUPABASE_ANON_KEY (lib/config.dart).
// الجداول والسياسات: backend/schema.sql — والإيميلات: backend/supabase/functions — والشرح: DATABASE_SETUP.md
import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../app_state.dart';
import '../data/content.dart';
import 'backend.dart';

sb.SupabaseClient get _client => sb.Supabase.instance.client;

class SupabaseAuthService implements AuthService {
  AuthUser? _map(sb.User? u) {
    if (u == null) return null;
    final email = u.email ?? '';
    final raw = u.userMetadata?['name'];
    final name = raw is String && raw.trim().isNotEmpty ? raw.trim() : email.split('@').first;
    return AuthUser(name: name, email: email, isAdmin: u.appMetadata['role'] == 'admin');
  }

  @override
  AuthUser? get current => _map(_client.auth.currentUser);
  @override
  bool get isLocal => false;
  @override
  bool get canReset => true;

  // Supabase بيحفظ الجلسة لوحده، فخيار «خليني مسجّل» مش بيفرق هنا
  @override
  Future<AuthUser> signUp({required String name, required String email, required String password, required bool remember}) async {
    try {
      final r = await _client.auth.signUp(email: email.trim(), password: password, data: {'name': name.trim()});
      final u = _map(r.session?.user);
      if (u != null) return u;
      // تأكيد الإيميل مفعّل في Supabase: الحساب اتعمل بس لسه محتاج تأكيد
      throw const AuthException('confirm');
    } on sb.AuthException catch (e) {
      throw AuthException(e.message.toLowerCase().contains('already') ? 'exists' : 'unknown');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<AuthUser> signIn({required String email, required String password, required bool remember}) async {
    try {
      final r = await _client.auth.signInWithPassword(email: email.trim(), password: password);
      final u = _map(r.user);
      if (u == null) throw const AuthException('invalid');
      return u;
    } on sb.AuthException catch (e) {
      throw AuthException(e.message.toLowerCase().contains('not confirmed') ? 'unconfirmed' : 'invalid');
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> resetPassword(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(email.trim());
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Future<AuthUser> updateName(String name) async {
    try {
      await _client.auth.updateUser(sb.UserAttributes(data: {'name': name.trim()}));
    } catch (_) {
      throw const AuthException('unknown');
    }
    final u = current;
    if (u == null) throw const AuthException('invalid');
    return u;
  }

  @override
  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    final email = _client.auth.currentUser?.email;
    if (email == null) throw const AuthException('invalid');
    try {
      // نتأكد من كلمة السر القديمة الأول
      await _client.auth.signInWithPassword(email: email, password: oldPassword);
    } catch (_) {
      throw const AuthException('invalid');
    }
    try {
      await _client.auth.updateUser(sb.UserAttributes(password: newPassword));
    } catch (_) {
      throw const AuthException('unknown');
    }
  }

  @override
  Stream<void>? get changes => _client.auth.onAuthStateChange.map((_) {});
}

class SupabaseBackend implements Backend {
  @override
  bool get remote => true;

  @override
  Future<List<Notice>> notices() async {
    final rows = await _client.from('notices').select().order('created_at', ascending: false).limit(50);
    return [for (final r in rows) Notice.fromJson(Map<String, dynamic>.from(r))];
  }

  @override
  Stream<Notice> liveNotices() {
    final ctrl = StreamController<Notice>.broadcast();
    final ch = _client.channel('public:notices');
    ch
        .onPostgresChanges(
          event: sb.PostgresChangeEvent.insert,
          schema: 'public',
          table: 'notices',
          callback: (payload) => ctrl.add(Notice.fromJson(Map<String, dynamic>.from(payload.newRecord))),
        )
        .subscribe();
    ctrl.onCancel = () => _client.removeChannel(ch);
    return ctrl.stream;
  }

  @override
  Future<List<Activity>> activities() async {
    final rows = await _client.from('activities').select().order('created_at', ascending: true);
    return [
      for (final r in rows)
        Activity(
          issue: (r['issue'] as num).toInt(),
          title: r['title'] as String,
          time: r['time_text'] as String,
          materials: r['materials'] as String,
          steps: (r['steps'] as List).map((e) => e.toString()).toList(),
        ),
    ];
  }

  // الإدخال مسموح للمشرفين بس (سياسة RLS)، والـtrigger بيعمل إشعار لوحده
  @override
  Future<void> publishActivity(Activity a) async {
    await _client.from('activities').insert({'issue': a.issue, 'title': a.title, 'time_text': a.time, 'materials': a.materials, 'steps': a.steps});
  }

  @override
  Future<String> subscribe(Subscription s) async {
    final r = await _invoke('subscribe', {'email': s.email, 'topics': s.topics});
    final d = r.data;
    return d is Map && d['status'] != null ? d['status'].toString() : 'pending';
  }

  @override
  Future<void> unsubscribe(String email) async {
    await _invoke('subscribe', {'action': 'unsubscribe', 'email': email});
  }

  // الدوال عليها حدود طلبات: 429 بنحوّلها لاستثناء يفهمه التطبيق
  Future<sb.FunctionResponse> _invoke(String fn, Map<String, dynamic> body) async {
    try {
      return await _client.functions.invoke(fn, body: body);
    } on sb.FunctionException catch (e) {
      if (e.status == 429) throw const RateLimitedException();
      rethrow;
    }
  }

  @override
  Future<void> registerPush({required String token, required String platform, required List<String> topics}) async {
    await _invoke('push-register', {'action': 'register', 'token': token, 'platform': platform, 'topics': topics});
  }

  @override
  Future<void> unregisterPush(String token) async {
    await _invoke('push-register', {'action': 'unregister', 'token': token});
  }

  @override
  Future<Subscription?> mySubscription(String email) async {
    final row = await _client.from('subscribers').select('email, topics, status').eq('email', email.toLowerCase()).maybeSingle();
    if (row == null || row['status'] == 'unsubscribed') return null;
    return Subscription.fromTopics(row['email'] as String, (row['topics'] as List?) ?? const [], row['status'] as String);
  }
}
