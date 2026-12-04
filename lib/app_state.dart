import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cryptography/cryptography.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data/content.dart';
import 'config.dart';
import 'services/backend.dart';
import 'services/push.dart';
import 'theme.dart';

// ===================== تسجيل الدخول =====================
// ⚠ النسخة دي (LocalAuthService) تجريبية: الحسابات بتتخزّن على الجهاز نفسه بس،
// يعني مفيش حساب بيتنقل بين جهازين، ومفيش حماية حقيقية.
// لحسابات حقيقية: SupabaseAuthService في lib/services/supabase_backend.dart، وmain.dart بيختاره لوحده
// لما تمرّر SUPABASE_URL وSUPABASE_ANON_KEY (شوف lib/config.dart). باقي التطبيق بيشتغل زي ما هو.

class AuthUser {
  const AuthUser({required this.name, required this.email, this.isAdmin = false});
  final String name, email;
  final bool isAdmin; // مشرف (بينشر أعداد وأنشطة): بييجي من app_metadata.role في Supabase
  Map<String, dynamic> toJson() => {'name': name, 'email': email};
  factory AuthUser.fromJson(Map<String, dynamic> j) => AuthUser(name: j['name'] as String, email: j['email'] as String);
}

/// أكواد الأخطاء: invalid | exists | unavailable | storage | confirm | unconfirmed | unknown
class AuthException implements Exception {
  const AuthException(this.code);
  final String code;
  @override
  String toString() => 'AuthException($code)';
}

abstract class AuthService {
  AuthUser? get current;
  bool get isLocal;
  bool get canReset;
  Future<AuthUser> signUp({required String name, required String email, required String password, required bool remember});
  Future<AuthUser> signIn({required String email, required String password, required bool remember});
  Future<void> signOut();
  Future<void> resetPassword(String email);
  Future<AuthUser> updateName(String name);
  Future<void> changePassword({required String oldPassword, required String newPassword});

  /// بيتنادى لما الجلسة تتغيّر (Supabase بس). المحلي بيرجّع null.
  Stream<void>? get changes;
}

class LocalAuthService implements AuthService {
  LocalAuthService(this._prefs) {
    try {
      final s = _prefs.getString(_sesKey);
      if (s != null) _user = AuthUser.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (_) {
      _user = null;
    }
  }

  final SharedPreferences _prefs;
  static const _usersKey = 'manzour-users', _sesKey = 'manzour-session';
  AuthUser? _user;

  @override
  AuthUser? get current => _user;
  @override
  bool get isLocal => true;
  @override
  bool get canReset => false; // لو الـbackend بتاعك بيدعم استرجاع كلمة السر خليها true

  String _norm(String e) => e.trim().toLowerCase();

  Future<String> _hash(String pw, List<int> salt) async {
    try {
      final algo = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: 150000, bits: 256);
      final key = await algo.deriveKeyFromPassword(password: pw, nonce: salt);
      return base64Encode(await key.extractBytes());
    } catch (_) {
      throw const AuthException('unavailable');
    }
  }

  Map<String, dynamic> _readUsers() {
    try {
      final s = _prefs.getString(_usersKey);
      if (s == null) return {};
      final m = jsonDecode(s);
      return m is Map<String, dynamic> ? m : {};
    } catch (_) {
      return {};
    }
  }

  Future<void> _writeUsers(Map<String, dynamic> u) async {
    final ok = await _prefs.setString(_usersKey, jsonEncode(u));
    if (!ok) throw const AuthException('storage');
  }

  Future<AuthUser> _save(AuthUser u, bool remember) async {
    _user = u;
    // «خليني مسجّل دخول» = بنخزّن الجلسة. من غيرها الجلسة بتفضل في الذاكرة بس لحد ما التطبيق يتقفل.
    if (remember) {
      await _prefs.setString(_sesKey, jsonEncode(u.toJson()));
    } else {
      await _prefs.remove(_sesKey);
    }
    return u;
  }

  @override
  Future<AuthUser> signUp({required String name, required String email, required String password, required bool remember}) async {
    final mail = _norm(email);
    final nm = name.trim();
    final users = _readUsers();
    if (users.containsKey(mail)) throw const AuthException('exists');
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    users[mail] = {'name': nm, 'salt': base64Encode(salt), 'hash': await _hash(password, salt)};
    await _writeUsers(users);
    return _save(AuthUser(name: nm, email: mail), remember);
  }

  @override
  Future<AuthUser> signIn({required String email, required String password, required bool remember}) async {
    final mail = _norm(email);
    final u = _readUsers()[mail];
    // نفس الرسالة لو الإيميل مش موجود أو كلمة السر غلط
    if (u is! Map) throw const AuthException('invalid');
    final salt = base64Decode(u['salt'] as String);
    if (await _hash(password, salt) != u['hash']) throw const AuthException('invalid');
    return _save(AuthUser(name: u['name'] as String, email: mail), remember);
  }

  @override
  Future<void> signOut() async {
    _user = null;
    await _prefs.remove(_sesKey);
  }

  @override
  Future<void> resetPassword(String email) async => throw const AuthException('unknown');

  @override
  Stream<void>? get changes => null;

  @override
  Future<AuthUser> updateName(String name) async {
    final u = _user;
    if (u == null) throw const AuthException('invalid');
    final nm = name.trim();
    final users = _readUsers();
    final rec = users[u.email];
    if (rec is Map<String, dynamic>) {
      rec['name'] = nm;
      await _writeUsers(users);
    }
    _user = AuthUser(name: nm, email: u.email);
    if (_prefs.getString(_sesKey) != null) await _prefs.setString(_sesKey, jsonEncode(_user!.toJson()));
    return _user!;
  }

  @override
  Future<void> changePassword({required String oldPassword, required String newPassword}) async {
    final u = _user;
    final users = _readUsers();
    final rec = u == null ? null : users[u.email];
    if (u == null || rec is! Map<String, dynamic>) throw const AuthException('invalid');
    if (await _hash(oldPassword, base64Decode(rec['salt'] as String)) != rec['hash']) throw const AuthException('invalid');
    final rnd = Random.secure();
    final salt = List<int>.generate(16, (_) => rnd.nextInt(256));
    rec['salt'] = base64Encode(salt);
    rec['hash'] = await _hash(newPassword, salt);
    await _writeUsers(users);
  }
}

// ===================== حالة التطبيق =====================

enum ThemeChoice { system, light, dark }

class AppController extends ChangeNotifier with WidgetsBindingObserver {
  AppController(this.prefs, this.auth, this.backend)
      : _mode = _initialMode(prefs),
        _fontPct = (prefs.getDouble(_fontKey) ?? 100).clamp(85, 140).toDouble(),
        _hc = prefs.getBool(_hcKey) ?? false,
        _reduce = prefs.getBool(_reduceKey) ?? false,
        _notifyOn = prefs.getBool(_notifyKey) ?? true,
        _muted = (prefs.getStringList(_mutedKey) ?? const <String>[]).toSet(),
        _readIds = (prefs.getStringList(_readKey) ?? const <String>[]).toSet(),
        _pushOn = prefs.getBool(_pushKey) ?? false,
        _sub = Subscription.tryParse(prefs.getString(_subKey)) {
    _dark = _resolveDark();
    _pal = Pal.of(_dark, _hc);
    WidgetsBinding.instance.addObserver(this);
    _authSub = auth.changes?.listen((_) {
      notifyListeners();
      refreshSubscription();
    });
  }

  final SharedPreferences prefs;
  final AuthService auth;
  final Backend backend;
  final GlobalKey rootKey = GlobalKey(); // للقطة الشاشة في انتقال الدارك/لايت
  final ValueNotifier<String?> sectionRequest = ValueNotifier<String?>(null); // الهيدر بيطلب من الرئيسية تنزل لأول الصفحة
  final ValueNotifier<Notice?> incoming = ValueNotifier<Notice?>(null); // إشعار لسه واصل (بيظهر كـtoast)
  final GlobalKey<NavigatorState> navKey = GlobalKey<NavigatorState>(); // عشان الضغط على إشعار الجهاز يفتح الصفحة
  final PushService push = PushService.instance;

  /// main.dart بيظبطها: بتفتح صفحة لما المستخدم يدوس على إشعار جهاز
  void Function(String? route, int? issue)? onOpen;

  static const _themeKey = 'manzour-theme', _fontKey = 'manzour-font', _hcKey = 'manzour-hc', _reduceKey = 'manzour-reduce';
  static const _notifyKey = 'manzour-notify', _mutedKey = 'manzour-muted', _readKey = 'manzour-read-notices', _subKey = 'manzour-sub';
  static const _pushKey = 'manzour-push', _pushTokKey = 'manzour-push-token';

  ThemeChoice _mode;
  bool _hc, _reduce, _notifyOn;
  double _fontPct;
  late bool _dark;
  late Pal _pal;
  final Set<String> _muted, _readIds;
  Subscription? _sub;
  final List<Activity> _dyn = []; // أنشطة اتضافت بعد النسخة (من الجهاز أو من قاعدة البيانات)
  final List<Notice> _notices = [];
  StreamSubscription<Notice>? _live;
  StreamSubscription<void>? _authSub;
  final List<StreamSubscription<dynamic>> _pushSubs = [];
  bool _pushOn;
  String? _pushToken;

  static ThemeChoice _initialMode(SharedPreferences p) => switch (p.getString(_themeKey)) {
        'dark' => ThemeChoice.dark,
        'light' => ThemeChoice.light,
        _ => ThemeChoice.system,
      };

  bool _resolveDark() => _mode == ThemeChoice.system ? ui.PlatformDispatcher.instance.platformBrightness == Brightness.dark : _mode == ThemeChoice.dark;

  @override
  void didChangePlatformBrightness() {
    if (_mode != ThemeChoice.system) return;
    _dark = _resolveDark();
    _pal = Pal.of(_dark, _hc);
    notifyListeners();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _live?.cancel();
    _authSub?.cancel();
    for (final x in _pushSubs) {
      x.cancel();
    }
    super.dispose();
  }

  // ---------- المظهر والإتاحة (كلها بتتحفظ) ----------
  bool get dark => _dark;
  bool get hc => _hc;
  bool get reduceMotion => _reduce;
  double get fontPct => _fontPct;
  ThemeChoice get themeMode => _mode;
  Pal get pal => _pal;

  void setThemeMode(ThemeChoice m) {
    _mode = m;
    _dark = _resolveDark();
    _pal = Pal.of(_dark, _hc);
    prefs.setString(_themeKey, m.name);
    notifyListeners();
  }

  /// زرار الهيدر: بدّل بين فاتح وداكن
  void setDark(bool v, {bool save = true}) {
    if (save) {
      setThemeMode(v ? ThemeChoice.dark : ThemeChoice.light);
    } else {
      _dark = v;
      _pal = Pal.of(_dark, _hc);
      notifyListeners();
    }
  }

  void toggleHc() => setHc(!_hc);

  void setHc(bool v) {
    _hc = v;
    _pal = Pal.of(_dark, _hc);
    prefs.setBool(_hcKey, v);
    notifyListeners();
  }

  void setReduceMotion(bool v) {
    _reduce = v;
    prefs.setBool(_reduceKey, v);
    notifyListeners();
  }

  void setFont(double pct) {
    _fontPct = pct.clamp(85, 140).toDouble();
    prefs.setDouble(_fontKey, _fontPct);
    notifyListeners();
  }

  void bumpFont(int delta) => setFont(_fontPct + delta);

  // ---------- الحساب ----------
  AuthUser? get user => auth.current;
  /// المشرف الوحيد اللي بينشر أنشطة وأعداد (غيّر الإيميل هنا لو اتغيّر)
  static const adminEmail = 'abdo43assa@gmail.com';

  /// بس المشرف: لازم يكون مسجّل دخول بإيميل المشرف (أو عنده role=admin من Supabase)
  bool get canPublish {
    final u = user;
    if (u == null) return false;
    return u.isAdmin || u.email.trim().toLowerCase() == adminEmail;
  }

  void refreshUser() {
    notifyListeners();
    refreshSubscription();
  }

  Future<void> signOut() async {
    await auth.signOut();
    notifyListeners();
  }

  Future<void> updateName(String name) async {
    await auth.updateName(name);
    notifyListeners();
  }

  void requestSection(String id) {
    sectionRequest.value = null;
    sectionRequest.value = id;
  }

  // آخر صفحة وصلتلها في القارئ (للمسجّلين بس)
  String? _lastKey(int issue) => user == null ? null : 'manzour-last:${user!.email}:$issue';
  int? lastPage(int issue) {
    final k = _lastKey(issue);
    return k == null ? null : prefs.getInt(k);
  }

  void saveLastPage(int issue, int page) {
    final k = _lastKey(issue);
    if (k != null) prefs.setInt(k, page);
  }

  // ---------- الأنشطة ----------
  List<Activity> get activities => [...kActivities, ..._dyn];

  Future<void> addActivity(Activity a) async {
    await backend.publishActivity(a);
    _dyn.add(a);
    try {
      _setNotices(await backend.notices());
    } catch (_) {}
    notifyListeners();
  }

  // ---------- الإشعارات ----------
  List<Notice> get notices => List.unmodifiable(_notices);
  bool get notifyOn => _notifyOn;
  bool notifyKind(NoticeKind k) => !_muted.contains(k.name);
  bool isRead(String id) => _readIds.contains(id);
  int get unread => _notices.where((n) => !_readIds.contains(n.id) && notifyKind(n.kind)).length;

  void setNotifyOn(bool v) {
    _notifyOn = v;
    prefs.setBool(_notifyKey, v);
    notifyListeners();
  }

  void setNotifyKind(NoticeKind k, bool on) {
    on ? _muted.remove(k.name) : _muted.add(k.name);
    prefs.setStringList(_mutedKey, _muted.toList());
    notifyListeners();
    if (_pushOn) unawaited(_syncPush()); // الأنواع دي بتحدد إشعارات الجهاز كمان
  }

  void markRead(String id) {
    if (_readIds.add(id)) {
      prefs.setStringList(_readKey, _readIds.toList());
      notifyListeners();
    }
  }

  void markAllRead() {
    _readIds.addAll(_notices.map((n) => n.id));
    prefs.setStringList(_readKey, _readIds.toList());
    notifyListeners();
  }

  void _setNotices(List<Notice> list) {
    final byId = <String, Notice>{for (final n in _notices) n.id: n, for (final n in list) n.id: n};
    _notices
      ..clear()
      ..addAll(byId.values)
      ..sort((a, b) => b.at.compareTo(a.at));
  }

  /// إشعار جديد وصل (من Realtime أو من إشعار جهاز والتطبيق مفتوح)
  void receive(Notice n) {
    if (_notices.any((x) => x.id == n.id)) return;
    _setNotices([n]);
    if (_notifyOn && notifyKind(n.kind)) incoming.value = n;
    notifyListeners();
  }

  /// بيحمّل الإشعارات والأنشطة من الـbackend ويبدأ الاستقبال اللحظي. بيتنادى مرة عند التشغيل.
  Future<void> refresh() async {
    try {
      _setNotices(await backend.notices().timeout(const Duration(seconds: 8)));
    } catch (_) {}
    try {
      final acts = await backend.activities().timeout(const Duration(seconds: 8));
      _dyn
        ..clear()
        ..addAll(acts);
    } catch (_) {}
    notifyListeners();
    _live ??= backend.liveNotices().listen(receive, onError: (_) {});
    await refreshSubscription();
    if (_pushOn && push.available) {
      _listenPush();
      await _syncPush(); // بيجدّد تسجيل الجهاز وآخر ظهور
      try {
        final m = await push.initialMessage(); // التطبيق اتفتح من إشعار وهو مقفول
        if (m != null) {
          await Future<void>.delayed(const Duration(milliseconds: 400));
          onOpen?.call(PushService.routeOf(m), PushService.issueOf(m));
        }
      } catch (_) {}
    }
  }

  // ---------- إشعارات الجهاز وهو مقفول (FCM) ----------
  /// متاحة بس لو Firebase وSupabase متظبطين والجهاز مدعوم
  bool get pushSupported => kPushOn && backend.remote && PushService.platformSupported;
  bool get pushOn => _pushOn;

  List<String> _pushTopics() => [for (final k in NoticeKind.values) if (notifyKind(k)) k.name];

  void _listenPush() {
    if (_pushSubs.isNotEmpty || !push.available) return;
    _pushSubs.add(push.onTokenRefresh.listen((t) {
      _pushToken = t;
      prefs.setString(_pushTokKey, t);
      unawaited(_syncPush());
    }));
    _pushSubs.add(push.onMessage.listen((m) => receive(PushService.toNotice(m))));
    _pushSubs.add(push.onOpened.listen((m) => onOpen?.call(PushService.routeOf(m), PushService.issueOf(m))));
  }

  Future<void> _syncPush() async {
    final t = _pushToken ?? prefs.getString(_pushTokKey) ?? await push.currentToken();
    if (t == null) return;
    _pushToken = t;
    try {
      await backend.registerPush(token: t, platform: push.platformName, topics: _pushTopics());
    } catch (_) {}
  }

  /// بيشغّل/بيقفل إشعارات الجهاز. بيرجّع ok أو السبب (denied = المستخدم رفض الإذن).
  Future<PushState> setPush(bool on) async {
    if (!on) {
      final t = _pushToken ?? prefs.getString(_pushTokKey);
      _pushOn = false;
      await prefs.setBool(_pushKey, false);
      if (t != null) {
        try {
          await backend.unregisterPush(t);
        } catch (_) {}
      }
      await push.disable();
      _pushToken = null;
      await prefs.remove(_pushTokKey);
      notifyListeners();
      return PushState.ok;
    }
    if (!pushSupported) return PushState.unavailable;
    final r = await push.enable();
    if (r.state != PushState.ok) return r.state;
    try {
      await backend.registerPush(token: r.token!, platform: push.platformName, topics: _pushTopics());
    } on RateLimitedException {
      return PushState.error;
    } catch (_) {
      return PushState.error;
    }
    _pushOn = true;
    _pushToken = r.token;
    await prefs.setBool(_pushKey, true);
    await prefs.setString(_pushTokKey, r.token!);
    _listenPush();
    notifyListeners();
    return PushState.ok;
  }

  // ---------- الاشتراك بالإيميل ----------
  Subscription? get sub => _sub;

  Future<String> subscribe(Subscription s) async {
    final st = await backend.subscribe(s);
    _sub = s.copyWith(status: st);
    await prefs.setString(_subKey, jsonEncode(_sub!.toJson()));
    notifyListeners();
    return st;
  }

  Future<void> unsubscribe() async {
    final e = _sub?.email;
    if (e == null) return;
    await backend.unsubscribe(e);
    _sub = null;
    await prefs.remove(_subKey);
    notifyListeners();
  }

  /// لو مسجّل دخول والسيرفر متوصّل: هات حالة اشتراكك الحقيقية (مثلًا بعد ما أكّدت من الإيميل)
  Future<void> refreshSubscription() async {
    final u = user;
    if (!backend.remote || u == null) return;
    try {
      final s = await backend.mySubscription(u.email);
      if (s == null) return;
      _sub = s;
      await prefs.setString(_subKey, jsonEncode(s.toJson()));
      notifyListeners();
    } catch (_) {}
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child}) : super(notifier: controller);
  static AppController of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

// ربط Supabase الحقيقي (حسابات + إشعارات + اشتراك): lib/services/supabase_backend.dart والشرح في DATABASE_SETUP.md
