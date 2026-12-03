// إعدادات الربط بقاعدة البيانات.
// سيبهم فاضيين = التطبيق بيشتغل محلي من غير سيرفر (الحسابات والاشتراك على الجهاز بس).
// للربط الحقيقي مرّرهم وقت التشغيل من غير ما تكتبهم في الكود:
//   flutter run -d chrome --dart-define=SUPABASE_URL=https://xxxx.supabase.co --dart-define=SUPABASE_ANON_KEY=eyJ...
//   flutter build web      --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...
// الـanon key معمول يتحط في تطبيق العميل، والحماية الحقيقية بتيجي من سياسات RLS في backend/schema.sql.
// ممنوع تحط الـservice_role key هنا أبدًا.
const kSupabaseUrl = String.fromEnvironment('SUPABASE_URL', defaultValue: '');
const kSupabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY', defaultValue: '');
const kBackendOn = kSupabaseUrl != '' && kSupabaseAnonKey != '';

// ---------- إشعارات الجهاز وهو مقفول (Firebase Cloud Messaging) ----------
// دي مفاتيح مشروع Firebase (مش أسرار). من Firebase Console → Project settings → Your apps.
// لكل منصة (Android / iOS / Web) الـAPP_ID بيختلف، فمرّر اللي يخص المنصة اللي بتبنيها:
//   --dart-define=FIREBASE_API_KEY=... --dart-define=FIREBASE_APP_ID=... \
//   --dart-define=FIREBASE_SENDER_ID=... --dart-define=FIREBASE_PROJECT_ID=... \
//   --dart-define=FIREBASE_VAPID_KEY=...   (للويب بس: Cloud Messaging → Web Push certificates)
// لازم SUPABASE_* يكونوا متمرّرين كمان (التوكنات بتتسجّل في قاعدة البيانات).
const kFirebaseApiKey = String.fromEnvironment('FIREBASE_API_KEY', defaultValue: '');
const kFirebaseAppId = String.fromEnvironment('FIREBASE_APP_ID', defaultValue: '');
const kFirebaseSenderId = String.fromEnvironment('FIREBASE_SENDER_ID', defaultValue: '');
const kFirebaseProjectId = String.fromEnvironment('FIREBASE_PROJECT_ID', defaultValue: '');
const kFirebaseVapidKey = String.fromEnvironment('FIREBASE_VAPID_KEY', defaultValue: '');
const kPushOn = kBackendOn && kFirebaseApiKey != '' && kFirebaseAppId != '' && kFirebaseSenderId != '' && kFirebaseProjectId != '';
