// طبقة البيانات: واجهة واحدة والتطبيق مش فارق معاه بيشتغل على إيه.
//   LocalBackend    = كل حاجة على الجهاز (الوضع الحالي، من غير سيرفر)
//   SupabaseBackend = قاعدة بيانات حقيقية (lib/services/supabase_backend.dart)
import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../data/content.dart';

/// اشتراك الإيميل: أنهي أنواع تتبعتلك
class Subscription {
  const Subscription({required this.email, this.issues = true, this.activities = true, this.updates = true, this.status = 'active'});
  final String email;
  final bool issues, activities, updates;
  final String status; // active | pending (مستني تأكيد الإيميل)

  List<String> get topics => [if (issues) 'issue', if (activities) 'activity', if (updates) 'update'];

  Subscription copyWith({String? email, bool? issues, bool? activities, bool? updates, String? status}) => Subscription(
        email: email ?? this.email,
        issues: issues ?? this.issues,
        activities: activities ?? this.activities,
        updates: updates ?? this.updates,
        status: status ?? this.status,
      );

  factory Subscription.fromTopics(String email, Iterable<dynamic> topics, String status) {
    final t = topics.map((e) => e.toString()).toSet();
    return Subscription(email: email, issues: t.contains('issue'), activities: t.contains('activity'), updates: t.contains('update'), status: status);
  }

  Map<String, dynamic> toJson() => {'email': email, 'topics': topics, 'status': status};

  static Subscription? tryParse(String? s) {
    if (s == null) return null;
    try {
      final j = jsonDecode(s) as Map<String, dynamic>;
      return Subscription.fromTopics(j['email'] as String, (j['topics'] as List?) ?? const [], (j['status'] as String?) ?? 'active');
    } catch (_) {
      return null;
    }
  }
}

/// السيرفر رفض الطلب لأنه جه كتير في وقت قصير (HTTP 429)
class RateLimitedException implements Exception {
  const RateLimitedException();
  @override
  String toString() => 'RateLimitedException';
}

abstract class Backend {
  /// true = متوصّل بسيرفر حقيقي
  bool get remote;

  /// الإشعارات (الأحدث الأول)
  Future<List<Notice>> notices();

  /// إشعارات لحظية: كل ما حد ينشر عدد/نشاط/تحديث بيوصل هنا فورًا
  Stream<Notice> liveNotices();

  /// الأنشطة اللي اتضافت بعد النسخة (اللي في kActivities بتفضل جوه التطبيق)
  Future<List<Activity>> activities();
  Future<void> publishActivity(Activity a);

  /// بيرجّع الحالة: active أو pending (لازم تأكيد من الإيميل)
  Future<String> subscribe(Subscription s);
  Future<void> unsubscribe(String email);
  Future<Subscription?> mySubscription(String email);

  /// إشعارات الجهاز وهو مقفول: تسجيل/مسح توكن الجهاز (FCM)
  Future<void> registerPush({required String token, required String platform, required List<String> topics});
  Future<void> unregisterPush(String token);
}

class LocalBackend implements Backend {
  LocalBackend(this._p);
  final SharedPreferences _p;
  static const _actKey = 'manzour-extra-activities', _noticeKey = 'manzour-local-notices';

  @override
  bool get remote => false;

  List<Map<String, dynamic>> _readList(String key) {
    try {
      final s = _p.getString(key);
      if (s == null) return [];
      return (jsonDecode(s) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }

  @override
  Future<List<Notice>> notices() async => [...kNotices, ..._readList(_noticeKey).map(Notice.fromJson)];

  @override
  Stream<Notice> liveNotices() => const Stream<Notice>.empty();

  @override
  Future<List<Activity>> activities() async => _readList(_actKey).map(Activity.fromJson).toList();

  @override
  Future<void> publishActivity(Activity a) async {
    final acts = _readList(_actKey)..add(a.toJson());
    await _p.setString(_actKey, jsonEncode(acts));
    final n = Notice(id: 'local-act-${DateTime.now().millisecondsSinceEpoch}', kind: NoticeKind.activity, title: 'نشاط جديد: ${a.title}', body: 'اتضاف نشاط جديد في العدد ${a.issue}.', at: DateTime.now(), route: '/activities', issue: a.issue);
    final ns = _readList(_noticeKey)..add(n.toJson());
    await _p.setString(_noticeKey, jsonEncode(ns));
  }

  // من غير سيرفر مفيش إيميل بيتبعت: الاشتراك بيتسجّل على الجهاز بس (AppController بيحفظه)
  @override
  Future<String> subscribe(Subscription s) async => 'active';

  @override
  Future<void> unsubscribe(String email) async {}

  @override
  Future<Subscription?> mySubscription(String email) async => null;

  @override
  Future<void> registerPush({required String token, required String platform, required List<String> topics}) async {}

  @override
  Future<void> unregisterPush(String token) async {}
}
