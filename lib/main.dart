import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin.dart';
import 'privacy.dart';
import 'user.dart';

const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_ANON_KEY');
const kRed = Color(0xFFE50914);
const kBg = Color(0xFF0A0A0A);
const kCard = Color(0xFF1A1A1A);
const kCard2 = Color(0xFF2A2A2A);

typedef Json = Map<String, dynamic>;
final adminMode = ValueNotifier<bool>(false);
SupabaseClient get sb => Supabase.instance.client;
String myPhone() => (sb.auth.currentUser?.email ?? '').split('@').first;
final phoneRe = RegExp(r'^0[567][0-9]{8}$');

const statusAr = {
  'pending': 'قيد الانتظار',
  'accepted': 'مقبول',
  'processing': 'قيد المعالجة',
  'completed': 'مكتمل',
  'rejected': 'مرفوض',
};
Color statusColor(String s) =>
    {
      'pending': Colors.amber,
      'accepted': Colors.lightBlue,
      'processing': Colors.orange,
      'completed': Colors.green,
      'rejected': Colors.redAccent,
    }[s] ??
    Colors.grey;

String dzd(dynamic n) {
  final v = (n as num?) ?? 0;
  return '${v == v.roundToDouble() ? v.toInt() : v.toStringAsFixed(2)} دج';
}

String fmtDate(dynamic v) {
  final d = DateTime.tryParse('$v')?.toLocal();
  if (d == null) return '';
  String t(int n) => n.toString().padLeft(2, '0');
  return '${d.year}/${t(d.month)}/${t(d.day)}  ${t(d.hour)}:${t(d.minute)}';
}

String errMsg(Object e) {
  final s = e.toString();
  if (s.contains('SocketException') || s.contains('XMLHttpRequest') || s.contains('ClientException') || s.contains('Failed host lookup')) {
    return 'لا يوجد اتصال بالإنترنت';
  }
  const m = {
    'insufficient_balance': 'رصيدك غير كافٍ لإتمام الطلب',
    'offer_unavailable': 'هذا العرض غير متاح حالياً',
    'account_disabled': 'حسابك معطّل، تواصل مع الإدارة',
    'order_final': 'لا يمكن تغيير حالة طلب منتهٍ',
    'not_admin': 'ليست لديك صلاحيات الإدارة',
    'user_not_found': 'المستخدم غير موجود',
    'negative_balance': 'رصيد المستخدم لا يكفي للخصم',
    'invalid_phone': 'رقم الهاتف غير صحيح',
    'invalid_amount': 'المبلغ أو العدد غير صحيح',
  };
  for (final k in m.keys) {
    if (s.contains(k)) return m[k]!;
  }
  if (e is AuthException) {
    if (s.contains('Invalid login')) return 'رقم الهاتف أو كلمة المرور غير صحيحة';
    if (s.contains('already')) return 'هذا الرقم مسجّل مسبقاً';
    return e.message;
  }
  return 'حدث خطأ، حاول مرة أخرى';
}

void toast(BuildContext c, String m, {bool err = false}) {
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(
    content: Text(m),
    backgroundColor: err ? Colors.red.shade800 : Colors.green.shade700,
    behavior: SnackBarBehavior.floating,
  ));
}

Future<void> run(BuildContext c, Future<void> Function() f, {String? ok}) async {
  try {
    await f();
    if (ok != null && c.mounted) toast(c, ok);
  } catch (e) {
    if (c.mounted) toast(c, errMsg(e), err: true);
  }
}

Future<bool> confirm(BuildContext c, String title, String msg) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: kCard,
      title: Text(title),
      content: Text(msg),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return r == true;
}

Widget box({required Widget child, EdgeInsets padding = const EdgeInsets.all(14), VoidCallback? onTap}) => Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: kCard2)),
      child: Material(
        color: Colors.transparent,
        child: InkWell(borderRadius: BorderRadius.circular(16), onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );

Widget statusChip(String s) {
  final c = statusColor(s);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: c.withOpacity(.15), borderRadius: BorderRadius.circular(20), border: Border.all(color: c)),
    child: Text(statusAr[s] ?? s, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.bold)),
  );
}

class Countdown extends StatefulWidget {
  final DateTime end;
  const Countdown(this.end, {super.key});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? t;
  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  Widget cell(int v, String l) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(10)),
          child: Column(children: [
            Text(v.toString().padLeft(2, '0'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: kRed)),
            Text(l, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final left = widget.end.difference(DateTime.now());
    if (left.inSeconds <= 0) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(color: Colors.red.withOpacity(.15), borderRadius: BorderRadius.circular(10)),
        child: const Text('انتهت صلاحية العرض', textAlign: TextAlign.center, style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
      );
    }
    final days = left.inDays;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Row(children: [
        Icon(Icons.timer_outlined, size: 16, color: kRed),
        SizedBox(width: 6),
        Text('المدة المتبقية', style: TextStyle(color: Colors.grey, fontSize: 12)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        cell(days ~/ 30, 'شهر'),
        cell(days % 30, 'يوم'),
        cell(left.inHours % 24, 'ساعة'),
        cell(left.inMinutes % 60, 'دقيقة'),
      ]),
    ]);
  }
}

Widget orderTile(Json o, {VoidCallback? onTap}) => box(
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(o['offer_title'] ?? 'عرض محذوف', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
          statusChip('${o['status']}'),
        ]),
        const SizedBox(height: 8),
        Text('الرقم المستهدف: ${o['target_phone']}'),
        if (o['expires_at'] != null && o['status'] != 'rejected') ...[
          const SizedBox(height: 10),
          Countdown(DateTime.parse('${o['expires_at']}')),
        ],
        if ((o['admin_note'] ?? '').toString().isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(8)),
            child: Text('ملاحظة الإدارة: ${o['admin_note']}', style: const TextStyle(fontSize: 12)),
          ),
        ],
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(dzd(o['amount']), style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
          Text(fmtDate(o['created_at']), style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      ]),
    );

Widget balanceCard(dynamic b) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFFB00610), kRed]),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: kRed.withOpacity(.35), blurRadius: 16, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('رصيدك الحالي', style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 6),
        Text(dzd(b), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Colors.white)),
      ]),
    );

class Logo extends StatelessWidget {
  final double size;
  const Logo({super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Image.asset('assets/logo.png', height: size * 1.3, width: size * 1.3),
        SizedBox(width: size * .3),
        Text('FLEXO',
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w900,
              letterSpacing: 3,
              color: kRed,
              shadows: [Shadow(color: kRed.withOpacity(.6), blurRadius: 14)],
            )),
      ]);
}

class LiveList extends StatefulWidget {
  final Stream<List<Json>> Function() make;
  final Widget Function(BuildContext, List<Json>) builder;
  final String empty;
  final List<Json> Function()? cached;
  const LiveList({super.key, required this.make, required this.builder, this.empty = 'لا توجد بيانات', this.cached});
  @override
  State<LiveList> createState() => _LiveListState();
}

class _LiveListState extends State<LiveList> {
  late Stream<List<Json>> s = widget.make();
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Json>>(
        stream: s,
        builder: (c, snap) {
          final cache = widget.cached?.call() ?? <Json>[];
          if (snap.hasError && cache.isNotEmpty) {
            return Column(children: [
              Container(
                width: double.infinity,
                color: Colors.orange.shade900,
                padding: const EdgeInsets.all(8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.wifi_off, size: 16),
                  const SizedBox(width: 8),
                  const Text('لا يوجد اتصال، هذه عروض محفوظة'),
                  TextButton(onPressed: () => setState(() => s = widget.make()), child: const Text('تحديث')),
                ]),
              ),
              Expanded(child: widget.builder(c, cache)),
            ]);
          }
          if (!snap.hasData && !snap.hasError && cache.isNotEmpty) return widget.builder(c, cache);
          if (snap.hasError) {
            return Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off, size: 40, color: Colors.grey),
                const SizedBox(height: 8),
                Text(errMsg(snap.error!)),
                TextButton(onPressed: () => setState(() => s = widget.make()), child: const Text('إعادة المحاولة')),
              ]),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: kRed));
          if (snap.data!.isEmpty) return Center(child: Text(widget.empty, style: const TextStyle(color: Colors.grey)));
          return widget.builder(c, snap.data!);
        },
      );
}

class SettingsStream extends StatefulWidget {
  final Widget Function(BuildContext, Map<String, String>) builder;
  const SettingsStream({super.key, required this.builder});
  @override
  State<SettingsStream> createState() => _SettingsStreamState();
}

class _SettingsStreamState extends State<SettingsStream> {
  late final Stream<List<Json>> s = sb.from('settings').stream(primaryKey: ['key']);
  @override
  Widget build(BuildContext context) => StreamBuilder<List<Json>>(
        stream: s,
        builder: (c, sn) => widget.builder(c, {for (final r in (sn.data ?? <Json>[])) '${r['key']}': '${r['value'] ?? ''}'}),
      );
}

Stream<Json?> profileStream() => sb
    .from('profiles')
    .stream(primaryKey: ['id'])
    .eq('id', sb.auth.currentUser!.id)
    .map((l) => l.isEmpty ? null : l.first);

class ProfileStream extends StatefulWidget {
  final Widget Function(BuildContext, Json) builder;
  const ProfileStream({super.key, required this.builder});
  @override
  State<ProfileStream> createState() => _ProfileStreamState();
}

class _ProfileStreamState extends State<ProfileStream> {
  late final Stream<Json?> s = profileStream();
  @override
  Widget build(BuildContext context) => StreamBuilder<Json?>(
        stream: s,
        builder: (c, sn) {
          if (sn.hasError) return Padding(padding: const EdgeInsets.all(16), child: Text(errMsg(sn.error!)));
          final p = sn.data;
          if (p == null) return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator(color: kRed)));
          return widget.builder(c, p);
        },
      );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ready = _url.isNotEmpty && _key.isNotEmpty;
  if (ready) await Supabase.initialize(url: _url, anonKey: _key);
  runApp(FlexoApp(ready: ready));
}

class FlexoApp extends StatelessWidget {
  final bool ready;
  const FlexoApp({super.key, required this.ready});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FLEXO',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          scaffoldBackgroundColor: kBg,
          colorScheme: const ColorScheme.dark(primary: kRed, secondary: kRed, surface: kCard),
          appBarTheme: const AppBarTheme(backgroundColor: kBg, elevation: 0, centerTitle: true),
          inputDecorationTheme: InputDecorationTheme(
            filled: true,
            fillColor: kCard2,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
          elevatedButtonTheme: ElevatedButtonThemeData(
            style: ElevatedButton.styleFrom(
              backgroundColor: kRed,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 48),
              elevation: 6,
              shadowColor: kRed,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
          ),
          navigationBarTheme: NavigationBarThemeData(backgroundColor: kCard, indicatorColor: kRed.withOpacity(.3)),
        ),
        home: ready
            ? const SplashPage()
            : const Scaffold(
                body: Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('لم يتم ضبط مفاتيح Supabase.\nأضف SUPABASE_URL و SUPABASE_ANON_KEY في GitHub Secrets ثم أعد البناء.',
                        textAlign: TextAlign.center),
                  ),
                ),
              ),
      );
}

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});
  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2400), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const AuthGate(),
          transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
          transitionDuration: const Duration(milliseconds: 500),
        ),
      );
    });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: AnimatedBuilder(
            animation: c,
            builder: (_, __) {
              final s = Curves.easeOutBack.transform(c.value);
              final o = Curves.easeIn.transform(c.value).clamp(0.0, 1.0).toDouble();
              return Opacity(
                opacity: o,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Transform.scale(
                    scale: .5 + .5 * s,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(32),
                        boxShadow: [BoxShadow(color: kRed.withOpacity(.5), blurRadius: 40)],
                      ),
                      child: Image.asset('assets/logo.png', width: 130, height: 130),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('FLEXO', style: TextStyle(fontSize: 40, fontWeight: FontWeight.w900, letterSpacing: 6, color: kRed)),
                  const SizedBox(height: 8),
                  const Text('عروض الإنترنت وشحن الرصيد', style: TextStyle(color: Colors.grey)),
                  const SizedBox(height: 32),
                  SizedBox(
                    width: 140,
                    child: LinearProgressIndicator(value: c.value, color: kRed, backgroundColor: kCard2, minHeight: 3),
                  ),
                ]),
              );
            },
          ),
        ),
      );
}

String? _roleFor;

void syncRole() {
  final id = sb.auth.currentUser?.id;
  if (id == null) {
    _roleFor = null;
    adminMode.value = false;
    return;
  }
  if (_roleFor == id) return;
  _roleFor = id;
  sb.from('profiles').select('is_admin').eq('id', id).maybeSingle().then((r) {
    if (r != null && r['is_admin'] == true) adminMode.value = true;
  }).catchError((_) {});
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  StreamSubscription<AuthState>? sub;

  @override
  void initState() {
    super.initState();
    syncRole();
    sub = sb.auth.onAuthStateChange.listen((_) => syncRole());
  }

  @override
  void dispose() {
    sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<AuthState>(
        stream: sb.auth.onAuthStateChange,
        initialData: AuthState(AuthChangeEvent.initialSession, sb.auth.currentSession),
        builder: (c, snap) {
          if (sb.auth.currentSession == null) return const LoginPage();
          return ValueListenableBuilder<bool>(
            valueListenable: adminMode,
            builder: (c, a, _) => a ? const AdminHome() : const UserHome(),
          );
        },
      );
}

class LoginPage extends StatefulWidget {
  final bool admin;
  const LoginPage({super.key, this.admin = false});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final form = GlobalKey<FormState>();
  final phone = TextEditingController(), pass = TextEditingController(), name = TextEditingController();
  bool reg = false, busy = false, hide = true;

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      final p = phone.text.trim();
      final email = '$p@flexo.app';
      if (reg && !widget.admin) {
        final r = await sb.auth.signUp(email: email, password: pass.text, data: {'name': name.text.trim()});
        if (r.session == null && mounted) {
          toast(context, 'تم إنشاء الحساب، سجّل الدخول الآن');
          setState(() => reg = false);
        }
      } else {
        await sb.auth.signInWithPassword(email: email, password: pass.text);
        if (widget.admin) {
          final me = await sb.from('profiles').select('is_admin').eq('id', sb.auth.currentUser!.id).single();
          if (me['is_admin'] != true) {
            await sb.auth.signOut();
            throw 'not_admin';
          }
          adminMode.value = true;
          if (mounted) Navigator.pop(context);
        }
      }
    } catch (e) {
      if (mounted) toast(context, errMsg(e), err: true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: widget.admin ? AppBar() : null,
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: form,
              child: Column(children: [
                const Logo(size: 48),
                const SizedBox(height: 8),
                Text(widget.admin ? 'دخول الإدارة' : (reg ? 'إنشاء حساب جديد' : 'تسجيل الدخول'),
                    style: const TextStyle(fontSize: 18, color: Colors.white70)),
                const SizedBox(height: 28),
                if (reg && !widget.admin) ...[
                  TextFormField(
                    controller: name,
                    decoration: const InputDecoration(labelText: 'الاسم', prefixIcon: Icon(Icons.person)),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'أدخل اسمك' : null,
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(labelText: 'رقم الهاتف', prefixIcon: Icon(Icons.phone), counterText: ''),
                  validator: (v) => phoneRe.hasMatch((v ?? '').trim()) ? null : 'أدخل رقماً جزائرياً صحيحاً (10 أرقام)',
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: pass,
                  obscureText: hide,
                  decoration: InputDecoration(
                    labelText: 'كلمة المرور',
                    prefixIcon: const Icon(Icons.lock),
                    suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility : Icons.visibility_off), onPressed: () => setState(() => hide = !hide)),
                  ),
                  validator: (v) => (v ?? '').length < 6 ? '6 أحرف على الأقل' : null,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: busy ? null : submit,
                    child: busy
                        ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Text(reg && !widget.admin ? 'إنشاء الحساب' : 'دخول'),
                  ),
                ),
                if (!widget.admin) ...[
                  if (reg) const Text('بإنشاء حساب فإنك توافق على سياسة الخصوصية', style: TextStyle(color: Colors.grey, fontSize: 12)),
                  TextButton(
                    onPressed: () => setState(() => reg = !reg),
                    child: Text(reg ? 'لدي حساب؟ سجّل الدخول' : 'ليس لديك حساب؟ أنشئ حساباً'),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginPage(admin: true))),
                    child: const Text('دخول الإدارة', style: TextStyle(color: Colors.grey)),
                  ),
                  TextButton(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPage())),
                    child: const Text('سياسة الخصوصية', style: TextStyle(color: Colors.grey)),
                  ),
                ],
              ]),
            ),
          ),
        ),
      );
}
