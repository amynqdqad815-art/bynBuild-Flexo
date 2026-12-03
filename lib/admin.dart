import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'main.dart';
import 'user.dart';

Future<void> adjustBalance(BuildContext c, {String? userId, required bool add}) async {
  final ph = TextEditingController(), am = TextEditingController(), ds = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: kCard,
      title: Text(add ? 'إضافة رصيد' : 'خصم رصيد'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (userId == null) ...[
            TextField(controller: ph, keyboardType: TextInputType.phone, maxLength: 10, decoration: const InputDecoration(labelText: 'رقم هاتف المستخدم', counterText: '')),
            const SizedBox(height: 10),
          ],
          TextField(controller: am, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'المبلغ (دج)')),
          const SizedBox(height: 10),
          TextField(controller: ds, decoration: const InputDecoration(labelText: 'الوصف (اختياري)')),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('تنفيذ')),
      ],
    ),
  );
  if (ok != true || !c.mounted) return;
  final a = double.tryParse(am.text.trim().replaceAll(',', '.'));
  if (a == null || a <= 0) return toast(c, 'أدخل مبلغاً صحيحاً', err: true);
  await run(c, () async {
    var id = userId;
    if (id == null) {
      final r = await sb.from('profiles').select('id').eq('phone', ph.text.trim()).maybeSingle();
      if (r == null) throw 'user_not_found';
      id = r['id'] as String;
    }
    final desc = ds.text.trim().isEmpty ? (add ? 'شحن رصيد من الإدارة' : 'خصم من الإدارة') : ds.text.trim();
    await sb.rpc('admin_adjust_balance', params: {'p_user': id, 'p_amount': add ? a : -a, 'p_desc': desc});
  }, ok: add ? 'تمت إضافة الرصيد' : 'تم الخصم');
}

class AdminHome extends StatefulWidget {
  const AdminHome({super.key});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  int i = 0;
  static const pages = [StatsTab(), UsersTab(), AdminOffersTab(), AdminOrdersTab(), BalancesTab()];
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Logo(size: 22),
          actions: [
            IconButton(
              tooltip: 'عرض كمستخدم',
              icon: const Icon(Icons.person_outline),
              onPressed: () => adminMode.value = false,
            ),
            IconButton(
              tooltip: 'الإعدادات',
              icon: const Icon(Icons.settings),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsPage())),
            ),
            IconButton(
              tooltip: 'بطاقات الرصيد',
              icon: const Icon(Icons.card_giftcard),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CardsPage())),
            ),
            IconButton(
              icon: const Icon(Icons.logout),
              onPressed: () async {
                adminMode.value = false;
                await sb.auth.signOut();
              },
            ),
          ],
        ),
        body: pages[i],
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'الرئيسية'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'المستخدمون'),
            NavigationDestination(icon: Icon(Icons.local_offer_outlined), selectedIcon: Icon(Icons.local_offer), label: 'العروض'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'الطلبات'),
            NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'الأرصدة'),
          ],
        ),
      );
}

Future<String?> askNote(BuildContext c, String title, String msg) async {
  final ctl = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: kCard,
      title: Text(title),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(msg),
        const SizedBox(height: 12),
        TextField(controller: ctl, maxLines: 2, decoration: const InputDecoration(labelText: 'ملاحظة للعميل (اختياري)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد')),
      ],
    ),
  );
  return ok == true ? ctl.text.trim() : null;
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ann = TextEditingController(), sup = TextEditingController();
  bool loading = true, busy = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final r = await sb.from('settings').select();
      for (final x in r) {
        if (x['key'] == 'announcement') ann.text = '${x['value'] ?? ''}';
        if (x['key'] == 'support') sup.text = '${x['value'] ?? ''}';
      }
    } catch (e) {
      if (mounted) toast(context, errMsg(e), err: true);
    }
    if (mounted) setState(() => loading = false);
  }

  Future<void> save() async {
    setState(() => busy = true);
    await run(context, () async {
      await sb.from('settings').upsert([
        {'key': 'announcement', 'value': ann.text.trim()},
        {'key': 'support', 'value': sup.text.trim()},
      ]);
    }, ok: 'تم الحفظ');
    if (mounted) setState(() => busy = false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('الإعدادات')),
        body: loading
            ? const Center(child: CircularProgressIndicator(color: kRed))
            : ListView(padding: const EdgeInsets.all(16), children: [
                TextField(controller: ann, maxLines: 3, decoration: const InputDecoration(labelText: 'رسالة إعلان تظهر لكل المستخدمين (اتركها فارغة لإخفائها)')),
                const SizedBox(height: 14),
                TextField(controller: sup, decoration: const InputDecoration(labelText: 'وسيلة التواصل مع الإدارة (رقم أو واتساب)')),
                const SizedBox(height: 20),
                ElevatedButton(onPressed: busy ? null : save, child: const Text('حفظ')),
              ]),
      );
}

// ---------------- الإحصائيات ----------------
class StatsTab extends StatefulWidget {
  const StatsTab({super.key});
  @override
  State<StatsTab> createState() => _StatsTabState();
}

class _StatsTabState extends State<StatsTab> {
  late Future<Json> fut = load();

  Future<Json> load() async {
    final u = await sb.from('profiles').select('balance');
    final o = await sb.from('orders').select('amount,status,created_at');
    final now = DateTime.now();
    var today = 0;
    num revenue = 0, bal = 0;
    final by = <String, int>{for (final k in statusAr.keys) k: 0};
    for (final r in o) {
      final s = '${r['status']}';
      by[s] = (by[s] ?? 0) + 1;
      if (s == 'completed') revenue += (r['amount'] as num);
      final d = DateTime.tryParse('${r['created_at']}')?.toLocal();
      if (d != null && d.year == now.year && d.month == now.month && d.day == now.day) today++;
    }
    for (final r in u) {
      bal += (r['balance'] as num);
    }
    return {'users': u.length, 'balance': bal, 'orders': o.length, 'today': today, 'revenue': revenue, 'by': by};
  }

  Widget stat(IconData i, String label, String v) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(16), border: Border.all(color: kCard2)),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(i, color: kRed),
          const SizedBox(height: 6),
          FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900))),
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      );

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        color: kRed,
        onRefresh: () async {
          setState(() => fut = load());
          await fut.catchError((_) => <String, dynamic>{});
        },
        child: FutureBuilder<Json>(
          future: fut,
          builder: (c, s) {
            if (s.hasError) {
              return ListView(children: [
                const SizedBox(height: 120),
                Center(child: Text(errMsg(s.error!))),
                Center(child: TextButton(onPressed: () => setState(() => fut = load()), child: const Text('إعادة المحاولة'))),
              ]);
            }
            if (!s.hasData) return const Center(child: CircularProgressIndicator(color: kRed));
            final d = s.data!;
            final by = d['by'] as Map<String, int>;
            return ListView(padding: const EdgeInsets.all(16), children: [
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.5,
                children: [
                  stat(Icons.people, 'المستخدمون', '${d['users']}'),
                  stat(Icons.today, 'طلبات اليوم', '${d['today']}'),
                  stat(Icons.receipt_long, 'إجمالي الطلبات', '${d['orders']}'),
                  stat(Icons.hourglass_top, 'قيد الانتظار', '${by['pending']}'),
                  stat(Icons.account_balance_wallet, 'أرصدة المستخدمين', dzd(d['balance'])),
                  stat(Icons.payments, 'مبيعات مكتملة', dzd(d['revenue'])),
                ],
              ),
              const SizedBox(height: 18),
              const Text('الطلبات حسب الحالة', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 10),
              for (final e in statusAr.entries)
                box(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    statusChip(e.key),
                    const Spacer(),
                    Text('${by[e.key]}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  ]),
                ),
              const Center(child: Text('اسحب للأسفل للتحديث', style: TextStyle(color: Colors.grey, fontSize: 12))),
            ]);
          },
        ),
      );
}

// ---------------- المستخدمون ----------------
class UsersTab extends StatefulWidget {
  const UsersTab({super.key});
  @override
  State<UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<UsersTab> {
  String q = '';
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            decoration: const InputDecoration(hintText: 'بحث برقم الهاتف أو الاسم', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: LiveList(
            make: () => sb.from('profiles').stream(primaryKey: ['id']).order('created_at', ascending: false),
            empty: 'لا يوجد مستخدمون',
            builder: (c, l) {
              final f = l.where((u) => '${u['phone']} ${u['name']}'.contains(q)).toList();
              if (f.isEmpty) return const Center(child: Text('لا نتائج', style: TextStyle(color: Colors.grey)));
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: f.length,
                itemBuilder: (c, i) {
                  final u = f[i];
                  return box(
                    onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => UserPage(u['id'] as String))),
                    child: Row(children: [
                      CircleAvatar(backgroundColor: kRed, child: Icon(u['is_admin'] == true ? Icons.shield : Icons.person, color: Colors.white)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${u['name'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          Text('${u['phone']}', style: const TextStyle(color: Colors.grey)),
                        ]),
                      ),
                      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(dzd(u['balance']), style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
                        if (u['active'] == false) const Text('معطّل', style: TextStyle(color: Colors.orange, fontSize: 12)),
                      ]),
                    ]),
                  );
                },
              );
            },
          ),
        ),
      ]);
}

class UserPage extends StatelessWidget {
  final String id;
  const UserPage(this.id, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تفاصيل المستخدم')),
        body: Column(children: [
          LiveList(
            make: () => sb.from('profiles').stream(primaryKey: ['id']).eq('id', id),
            builder: (c, l) {
              final u = l.first;
              final active = u['active'] != false;
              return Padding(
                padding: const EdgeInsets.all(16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  box(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${u['name'] ?? ''}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text('الهاتف: ${u['phone']}'),
                      Text('الرصيد: ${dzd(u['balance'])}', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
                      Text('تاريخ التسجيل: ${fmtDate(u['created_at'])}', style: const TextStyle(color: Colors.grey)),
                      Text('الحالة: ${active ? 'نشط' : 'معطّل'}'),
                    ]),
                  ),
                  Row(children: [
                    Expanded(child: ElevatedButton(onPressed: () => adjustBalance(c, userId: id, add: true), child: const Text('إضافة رصيد'))),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), foregroundColor: kRed, side: const BorderSide(color: kRed)),
                        onPressed: () => adjustBalance(c, userId: id, add: false),
                        child: const Text('خصم رصيد'),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                    onPressed: () async {
                      if (await confirm(c, active ? 'تعطيل الحساب' : 'تفعيل الحساب', 'هل أنت متأكد؟')) {
                        if (c.mounted) await run(c, () => sb.rpc('admin_set_active', params: {'p_user': id, 'p_active': !active}), ok: 'تم التحديث');
                      }
                    },
                    child: Text(active ? 'تعطيل الحساب' : 'تفعيل الحساب'),
                  ),
                ]),
              );
            },
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Align(alignment: AlignmentDirectional.centerStart, child: Text('طلبات المستخدم', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LiveList(
              make: () => sb.from('orders').stream(primaryKey: ['id']).eq('user_id', id).order('created_at', ascending: false),
              empty: 'لا توجد طلبات',
              builder: (c, l) => ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: l.length,
                itemBuilder: (c, i) => orderTile(l[i], onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => OrderPage(l[i]['id'] as String)))),
              ),
            ),
          ),
        ]),
      );
}

// ---------------- العروض ----------------
class AdminOffersTab extends StatelessWidget {
  const AdminOffersTab({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kRed,
          foregroundColor: Colors.white,
          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OfferForm())),
          icon: const Icon(Icons.add),
          label: const Text('عرض جديد'),
        ),
        body: LiveList(
          make: () => sb.from('offers').stream(primaryKey: ['id']).order('created_at', ascending: false),
          empty: 'لا توجد عروض، أضف عرضك الأول',
          builder: (c, l) => ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
            itemCount: l.length,
            itemBuilder: (c, i) {
              final o = l[i];
              final on = o['status'] == 'active';
              return box(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(16)), child: offerImage(o['image_url'], h: 100)),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(children: [
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${o['title']}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('${dzd(o['price'])}  •  ${o['data_size'] ?? ''}  •  ${o['validity'] ?? ''}', style: const TextStyle(color: Colors.grey)),
                        ]),
                      ),
                      Switch(
                        value: on,
                        activeColor: kRed,
                        onChanged: (v) => run(c, () async {
                          await sb.from('offers').update({'status': v ? 'active' : 'disabled'}).eq('id', o['id']);
                        }),
                      ),
                      IconButton(icon: const Icon(Icons.edit), onPressed: () => Navigator.push(c, MaterialPageRoute(builder: (_) => OfferForm(offer: o)))),
                      IconButton(
                        icon: const Icon(Icons.delete, color: kRed),
                        onPressed: () async {
                          if (await confirm(c, 'حذف العرض', 'سيتم حذف "${o['title']}" نهائياً.') && c.mounted) {
                            await run(c, () async {
                              await sb.from('offers').delete().eq('id', o['id']);
                            }, ok: 'تم الحذف');
                          }
                        },
                      ),
                    ]),
                  ),
                ]),
              );
            },
          ),
        ),
      );
}

class OfferForm extends StatefulWidget {
  final Json? offer;
  const OfferForm({super.key, this.offer});
  @override
  State<OfferForm> createState() => _OfferFormState();
}

class _OfferFormState extends State<OfferForm> {
  final form = GlobalKey<FormState>();
  late final title = TextEditingController(text: widget.offer?['title']);
  late final desc = TextEditingController(text: widget.offer?['description']);
  late final price = TextEditingController(text: widget.offer == null ? '' : '${widget.offer!['price']}');
  late final size = TextEditingController(text: widget.offer?['data_size']);
  late final days = TextEditingController(text: widget.offer?['validity_days']?.toString() ?? '');
  late final img = TextEditingController(text: widget.offer?['image_url']);
  late bool active = (widget.offer?['status'] ?? 'active') == 'active';
  bool busy = false;

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    final m = {
      'title': title.text.trim(),
      'description': desc.text.trim(),
      'price': double.parse(price.text.trim().replaceAll(',', '.')),
      'data_size': size.text.trim(),
      'validity': '${int.parse(days.text.trim())} يوم',
      'validity_days': int.parse(days.text.trim()),
      'image_url': img.text.trim().isEmpty ? null : img.text.trim(),
      'status': active ? 'active' : 'disabled',
    };
    try {
      if (widget.offer == null) {
        await sb.from('offers').insert(m);
      } else {
        await sb.from('offers').update(m).eq('id', widget.offer!['id']);
      }
      if (mounted) {
        toast(context, 'تم الحفظ');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, errMsg(e), err: true);
    }
    if (mounted) setState(() => busy = false);
  }

  Widget f(TextEditingController c, String l, {bool req = false, TextInputType? k, int lines = 1}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextFormField(
          controller: c,
          keyboardType: k,
          maxLines: lines,
          decoration: InputDecoration(labelText: l),
          validator: (v) => req && (v ?? '').trim().isEmpty ? 'مطلوب' : null,
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.offer == null ? 'عرض جديد' : 'تعديل العرض')),
        body: Form(
          key: form,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            f(title, 'اسم العرض', req: true),
            f(desc, 'الوصف', lines: 2),
            TextFormField(
              controller: price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'السعر (دج)'),
              validator: (v) {
                final n = double.tryParse((v ?? '').trim().replaceAll(',', '.'));
                return n == null || n < 0 ? 'أدخل سعراً صحيحاً' : null;
              },
            ),
            const SizedBox(height: 12),
            f(size, 'حجم الإنترنت (مثال: 20 GB)', req: true),
            TextFormField(
              controller: days,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'مدة الصلاحية بالأيام (مثال: 30)'),
              validator: (v) {
                final n = int.tryParse((v ?? '').trim());
                return n == null || n <= 0 ? 'أدخل عدد أيام صحيحاً' : null;
              },
            ),
            const SizedBox(height: 12),
            f(img, 'رابط صورة العرض (اختياري)', k: TextInputType.url),
            SwitchListTile(value: active, activeColor: kRed, title: const Text('العرض مفعّل'), onChanged: (v) => setState(() => active = v)),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: busy ? null : save, child: const Text('حفظ')),
          ]),
        ),
      );
}

// ---------------- الطلبات ----------------
class AdminOrdersTab extends StatefulWidget {
  const AdminOrdersTab({super.key});
  @override
  State<AdminOrdersTab> createState() => _AdminOrdersTabState();
}

class _AdminOrdersTabState extends State<AdminOrdersTab> {
  String filter = 'all', q = '';
  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            decoration: const InputDecoration(hintText: 'بحث برقم الهاتف أو اسم العرض', prefixIcon: Icon(Icons.search)),
          ),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final e in {'all': 'الكل', ...statusAr}.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(e.value),
                    selected: filter == e.key,
                    selectedColor: kRed,
                    onSelected: (_) => setState(() => filter = e.key),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: LiveList(
            make: () => sb.from('orders').stream(primaryKey: ['id']).order('created_at', ascending: false),
            empty: 'لا توجد طلبات',
            builder: (c, l) {
              final f = l.where((o) => (filter == 'all' || o['status'] == filter) && '${o['target_phone']} ${o['offer_title']} ${o['id']}'.contains(q)).toList();
              if (f.isEmpty) return const Center(child: Text('لا نتائج', style: TextStyle(color: Colors.grey)));
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: f.length,
                itemBuilder: (c, i) => orderTile(f[i], onTap: () => Navigator.push(c, MaterialPageRoute(builder: (_) => OrderPage(f[i]['id'] as String)))),
              );
            },
          ),
        ),
      ]);
}

class OrderPage extends StatelessWidget {
  final String id;
  const OrderPage(this.id, {super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('تفاصيل الطلب')),
        body: LiveList(
          make: () => sb.from('orders').stream(primaryKey: ['id']).eq('id', id),
          builder: (c, l) {
            final o = l.first;
            final st = '${o['status']}';
            final isFinal = st == 'completed' || st == 'rejected';
            return ListView(padding: const EdgeInsets.all(16), children: [
              box(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(child: Text('${o['offer_title'] ?? 'عرض محذوف'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                    statusChip(st),
                  ]),
                  const SizedBox(height: 10),
                  Text('الرقم المستهدف: ${o['target_phone']}'),
                  Text('المبلغ: ${dzd(o['amount'])}', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
                  Text('التاريخ: ${fmtDate(o['created_at'])}'),
                  if ((o['admin_note'] ?? '').toString().isNotEmpty) Text('ملاحظة الإدارة: ${o['admin_note']}', style: const TextStyle(color: Colors.orange)),
                  const SizedBox(height: 6),
                  FutureBuilder<Json?>(
                    future: sb.from('profiles').select('phone,name').eq('id', o['user_id']).maybeSingle(),
                    builder: (c, s) => Text(s.data == null ? 'العميل: ...' : 'العميل: ${s.data!['name'] ?? ''} (${s.data!['phone']})'),
                  ),
                ]),
              ),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(double.infinity, 44)),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: '${o['target_phone']}'));
                  toast(c, 'تم نسخ الرقم المستهدف');
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('نسخ الرقم المستهدف'),
              ),
              const SizedBox(height: 10),
              if (isFinal)
                const Padding(padding: EdgeInsets.all(8), child: Text('هذا الطلب منتهٍ ولا يمكن تغيير حالته.', style: TextStyle(color: Colors.grey)))
              else ...[
                for (final e in statusAr.entries.where((e) => e.key != 'pending' && e.key != st))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: ElevatedButton(
                      style: e.key == 'rejected' ? ElevatedButton.styleFrom(backgroundColor: Colors.grey.shade800) : null,
                      onPressed: () async {
                        final msg = e.key == 'rejected' ? 'سيتم رفض الطلب وإرجاع المبلغ إلى محفظة العميل.' : 'تغيير الحالة إلى "${e.value}"؟';
                        final note = await askNote(c, e.value, msg);
                        if (note != null && c.mounted) {
                          await run(c, () => sb.rpc('admin_set_order_status', params: {'p_order': id, 'p_status': e.key, 'p_note': note}), ok: 'تم تحديث الحالة');
                        }
                      },
                      child: Text(e.key == 'accepted' ? 'قبول الطلب' : e.key == 'rejected' ? 'رفض الطلب' : e.key == 'completed' ? 'إتمام الطلب' : 'قيد المعالجة'),
                    ),
                  ),
              ],
            ]);
          },
        ),
      );
}

// ---------------- بطاقات الرصيد ----------------
String fmtCode(String s) => RegExp('.{1,4}').allMatches(s).map((m) => m[0]!).join('-');

Future<void> createCards(BuildContext c) async {
  final am = TextEditingController(), n = TextEditingController(text: '1');
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('إنشاء بطاقات رصيد'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: am, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'قيمة البطاقة (دج)')),
        const SizedBox(height: 10),
        TextField(controller: n, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'عدد البطاقات (1 - 100)')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('إنشاء')),
      ],
    ),
  );
  if (ok != true || !c.mounted) return;
  final a = double.tryParse(am.text.trim().replaceAll(',', '.'));
  final k = int.tryParse(n.text.trim());
  if (a == null || a <= 0 || k == null || k < 1 || k > 100) return toast(c, 'أدخل قيمة وعدداً صحيحين', err: true);
  await run(c, () async {
    final r = await sb.rpc('admin_create_cards', params: {'p_amount': a, 'p_count': k});
    final codes = (r as List).map((e) => fmtCode('$e')).toList();
    if (!c.mounted) return;
    final text = codes.join('\n');
    await showDialog<void>(
      context: c,
      builder: (d) => AlertDialog(
        backgroundColor: kCard,
        title: Text('تم إنشاء ${codes.length} بطاقة (${dzd(a)})'),
        content: SingleChildScrollView(child: SelectableText(text, style: const TextStyle(fontSize: 16, letterSpacing: 1, height: 1.8))),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: text));
              toast(c, 'تم نسخ الرموز');
            },
            child: const Text('نسخ الكل'),
          ),
          ElevatedButton(onPressed: () => Navigator.pop(d), child: const Text('تم')),
        ],
      ),
    );
  });
}

class CardsPage extends StatefulWidget {
  const CardsPage({super.key});
  @override
  State<CardsPage> createState() => _CardsPageState();
}

class _CardsPageState extends State<CardsPage> {
  String f = 'all';
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('بطاقات الرصيد'),
          actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => createCards(context))],
        ),
        body: Column(children: [
          SizedBox(
            height: 52,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.all(8),
              children: [
                for (final e in {'all': 'الكل', 'free': 'غير مستعملة', 'used': 'مستعملة'}.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(label: Text(e.value), selected: f == e.key, selectedColor: kRed, onSelected: (_) => setState(() => f = e.key)),
                  ),
              ],
            ),
          ),
          Expanded(
            child: LiveList(
              make: () => sb.from('cards').stream(primaryKey: ['id']).order('created_at', ascending: false),
              empty: 'لا توجد بطاقات، اضغط + لإنشاء بطاقات',
              builder: (c, l) {
                final x = l.where((r) => f == 'all' || (f == 'used') == (r['used_at'] != null)).toList();
                if (x.isEmpty) return const Center(child: Text('لا توجد نتائج', style: TextStyle(color: Colors.grey)));
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  itemCount: x.length,
                  itemBuilder: (c, i) {
                    final r = x[i];
                    final used = r['used_at'] != null;
                    return box(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: fmtCode('${r['code']}')));
                        toast(c, 'تم نسخ الرمز');
                      },
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(fmtCode('${r['code']}'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1, color: used ? Colors.grey : Colors.white, decoration: used ? TextDecoration.lineThrough : null)),
                            const SizedBox(height: 4),
                            Text('${dzd(r['amount'])}  •  ${used ? 'استُعملت ${fmtDate(r['used_at'])}' : 'غير مستعملة'}', style: TextStyle(color: used ? Colors.orange : Colors.green, fontSize: 12)),
                          ]),
                        ),
                        if (!used)
                          IconButton(
                            icon: const Icon(Icons.delete, color: kRed),
                            onPressed: () async {
                              if (await confirm(c, 'حذف البطاقة', 'سيتم حذف هذه البطاقة نهائياً.') && c.mounted) {
                                await run(c, () async {
                                  await sb.from('cards').delete().eq('id', r['id']);
                                }, ok: 'تم الحذف');
                              }
                            },
                          ),
                      ]),
                    );
                  },
                );
              },
            ),
          ),
        ]),
      );
}

// ---------------- الأرصدة ----------------
class BalancesTab extends StatefulWidget {
  const BalancesTab({super.key});
  @override
  State<BalancesTab> createState() => _BalancesTabState();
}

class _BalancesTabState extends State<BalancesTab> {
  Map<String, String> phones = {};
  String tf = 'all';

  @override
  void initState() {
    super.initState();
    loadPhones();
  }

  Future<void> loadPhones() async {
    try {
      final r = await sb.from('profiles').select('id,phone');
      if (mounted) setState(() => phones = {for (final u in r) u['id'] as String: u['phone'] as String});
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () async {
                  await adjustBalance(context, add: true);
                  loadPhones();
                },
                icon: const Icon(Icons.add),
                label: const Text('إضافة رصيد'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), foregroundColor: kRed, side: const BorderSide(color: kRed)),
                onPressed: () => adjustBalance(context, add: false),
                icon: const Icon(Icons.remove),
                label: const Text('خصم رصيد'),
              ),
            ),
          ]),
        ),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final e in {'all': 'الكل', 'topup': 'شحن', 'deduct': 'خصم', 'order': 'طلبات', 'refund': 'استرجاع'}.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(label: Text(e.value), selected: tf == e.key, selectedColor: kRed, onSelected: (_) => setState(() => tf = e.key)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LiveList(
            make: () => sb.from('wallet_tx').stream(primaryKey: ['id']).order('created_at', ascending: false).limit(200),
            empty: 'لا توجد عمليات',
            builder: (c, l) {
              final x = l.where((t) => tf == 'all' || t['type'] == tf).toList();
              if (x.isEmpty) return const Center(child: Text('لا توجد عمليات', style: TextStyle(color: Colors.grey)));
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: x.length,
                itemBuilder: (c, i) => txTile(x[i], phone: phones[x[i]['user_id']] ?? '—'),
              );
            },
          ),
        ),
      ]);
}
