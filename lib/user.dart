import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'cache.dart';
import 'main.dart';
import 'privacy.dart';

class UserHome extends StatefulWidget {
  const UserHome({super.key});
  @override
  State<UserHome> createState() => _UserHomeState();
}

class _UserHomeState extends State<UserHome> {
  int i = 0;
  static const pages = [OffersTab(), OrdersTab(), WalletTab(), ProfileTab()];
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: pages[i]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: i,
          onDestinationSelected: (v) => setState(() => i = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.local_offer_outlined), selectedIcon: Icon(Icons.local_offer), label: 'العروض'),
            NavigationDestination(icon: Icon(Icons.receipt_long_outlined), selectedIcon: Icon(Icons.receipt_long), label: 'طلباتي'),
            NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), selectedIcon: Icon(Icons.account_balance_wallet), label: 'المحفظة'),
            NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'حسابي'),
          ],
        ),
      );
}

class OffersTab extends StatefulWidget {
  const OffersTab({super.key});
  @override
  State<OffersTab> createState() => _OffersTabState();
}

class _OffersTabState extends State<OffersTab> {
  String q = '';
  String sort = 'asc';
  @override
  Widget build(BuildContext context) => Column(children: [
        ProfileStream(
          builder: (c, p) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(children: [
              Row(children: [
                const Logo(),
                const Spacer(),
                Flexible(child: Text('مرحباً ${p['name'] ?? ''} 👋', overflow: TextOverflow.ellipsis)),
              ]),
              const SizedBox(height: 12),
              balanceCard(p['balance']),
            ]),
          ),
        ),
        SettingsStream(
          builder: (c, m) => (m['announcement'] ?? '').trim().isEmpty
              ? const SizedBox.shrink()
              : Container(
                  width: double.infinity,
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: kRed.withOpacity(.12), borderRadius: BorderRadius.circular(12), border: Border.all(color: kRed.withOpacity(.5))),
                  child: Row(children: [
                    const Icon(Icons.campaign, color: kRed),
                    const SizedBox(width: 10),
                    Expanded(child: Text(m['announcement']!.trim())),
                  ]),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => q = v.trim()),
            decoration: const InputDecoration(hintText: 'ابحث عن عرض', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: [
            ChoiceChip(label: const Text('الأرخص أولاً'), selected: sort == 'asc', selectedColor: kRed, onSelected: (_) => setState(() => sort = 'asc')),
            const SizedBox(width: 8),
            ChoiceChip(label: const Text('الأغلى أولاً'), selected: sort == 'desc', selectedColor: kRed, onSelected: (_) => setState(() => sort = 'desc')),
          ]),
        ),
        Expanded(
          child: LiveList(
            make: () => sb.from('offers').stream(primaryKey: ['id']).eq('status', 'active').order('price'),
            empty: 'لا توجد عروض متاحة حالياً',
            cached: loadOffers,
            builder: (c, l) {
              saveOffers(l);
              final f = l.where((o) => '${o['title']} ${o['data_size']} ${o['validity']}'.contains(q)).toList();
              f.sort((a, b) => sort == 'asc' ? ((a['price'] as num).compareTo(b['price'] as num)) : ((b['price'] as num).compareTo(a['price'] as num)));
              if (f.isEmpty) return const Center(child: Text('لا توجد نتائج', style: TextStyle(color: Colors.grey)));
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                itemCount: f.length,
                itemBuilder: (c, i) => OfferCard(f[i]),
              );
            },
          ),
        ),
      ]);
}

Widget offerImage(String? url, {double h = 140}) => CachedImg(url: url, h: h);

Widget infoChip(IconData i, String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: kCard2, borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 16, color: kRed),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(fontSize: 13)),
      ]),
    );

Future<num?> _myBalance() async {
  try {
    final r = await sb.from('profiles').select('balance').eq('id', sb.auth.currentUser!.id).single();
    return r['balance'] as num;
  } catch (_) {
    return null;
  }
}

class OfferCard extends StatelessWidget {
  final Json o;
  const OfferCard(this.o, {super.key});

  Future<void> order(BuildContext c) async {
    final ctl = TextEditingController(text: myPhone());
    final num? bal = await _myBalance();
    final num price = (o['price'] as num?) ?? 0;
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        backgroundColor: kCard,
        title: Text('طلب ${o['title']}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('السعر: ${dzd(o['price'])}', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
          if (bal != null) ...[
            const SizedBox(height: 4),
            Text('رصيدك: ${dzd(bal)}'),
            Text(bal >= price ? 'الرصيد بعد الطلب: ${dzd(bal - price)}' : 'رصيدك غير كافٍ، اشحن محفظتك أولاً', style: TextStyle(color: bal >= price ? Colors.grey : Colors.redAccent)),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: ctl,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: const InputDecoration(labelText: 'رقم الهاتف المستهدف', counterText: ''),
          ),
          const SizedBox(height: 8),
          const Text('سيُخصم المبلغ من محفظتك.', style: TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: (bal != null && bal < price) ? null : () => Navigator.pop(d, true), child: const Text('تأكيد الطلب')),
        ],
      ),
    );
    if (ok != true || !c.mounted) return;
    final phone = ctl.text.trim();
    if (!phoneRe.hasMatch(phone)) {
      toast(c, 'أدخل رقماً جزائرياً صحيحاً (10 أرقام)', err: true);
      return;
    }
    await run(c, () => sb.rpc('place_order', params: {'p_offer': o['id'], 'p_target': phone}), ok: 'تم إرسال طلبك بنجاح');
  }

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        decoration: BoxDecoration(color: kCard, borderRadius: BorderRadius.circular(18), border: Border.all(color: kCard2)),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          offerImage(o['image_url']),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${o['title']}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if ((o['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 4),
                Text('${o['description']}', style: const TextStyle(color: Colors.grey)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if ((o['data_size'] ?? '').toString().isNotEmpty) infoChip(Icons.data_usage, '${o['data_size']}'),
                if ((o['validity'] ?? '').toString().isNotEmpty) infoChip(Icons.timer_outlined, '${o['validity']}'),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                Text(dzd(o['price']), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900, color: kRed)),
                const Spacer(),
                ElevatedButton(onPressed: () => order(context), child: const Text('طلب العرض')),
              ]),
            ]),
          ),
        ]),
      );
}

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});
  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  String f = 'all';

  Future<void> details(BuildContext c, Json o) => showModalBottomSheet(
        context: c,
        backgroundColor: kCard,
        isScrollControlled: true,
        builder: (s) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${o['offer_title'] ?? 'عرض محذوف'}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
              statusChip('${o['status']}'),
            ]),
            const SizedBox(height: 10),
            Text('الرقم المستهدف: ${o['target_phone']}'),
            Text('المبلغ: ${dzd(o['amount'])}', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
            Text('التاريخ: ${fmtDate(o['created_at'])}'),
            if ((o['admin_note'] ?? '').toString().isNotEmpty) Text('ملاحظة الإدارة: ${o['admin_note']}', style: const TextStyle(color: Colors.orange)),
            if (o['expires_at'] != null && o['status'] != 'rejected') ...[
              const SizedBox(height: 10),
              Countdown(DateTime.parse('${o['expires_at']}')),
            ],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: '${o['target_phone']}'));
                    Navigator.pop(s);
                    toast(c, 'تم نسخ الرقم');
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('نسخ الرقم'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    Navigator.pop(s);
                    if (o['offer_id'] == null) return toast(c, 'هذا العرض لم يعد متوفراً', err: true);
                    if (!await confirm(c, 'إعادة الطلب', 'سيُخصم سعر العرض الحالي من محفظتك.')) return;
                    if (c.mounted) {
                      await run(c, () => sb.rpc('place_order', params: {'p_offer': o['offer_id'], 'p_target': o['target_phone']}), ok: 'تم إرسال طلبك بنجاح');
                    }
                  },
                  child: const Text('إعادة الطلب'),
                ),
              ),
            ]),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Column(children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('طلباتي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            children: [
              for (final e in {'all': 'الكل', ...statusAr}.entries)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(label: Text(e.value), selected: f == e.key, selectedColor: kRed, onSelected: (_) => setState(() => f = e.key)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LiveList(
            make: () => sb.from('orders').stream(primaryKey: ['id']).eq('user_id', sb.auth.currentUser!.id).order('created_at', ascending: false),
            empty: 'لا توجد طلبات بعد',
            builder: (c, l) {
              final x = l.where((o) => f == 'all' || o['status'] == f).toList();
              if (x.isEmpty) return const Center(child: Text('لا توجد طلبات بهذه الحالة', style: TextStyle(color: Colors.grey)));
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                itemCount: x.length,
                itemBuilder: (c, i) => orderTile(x[i], onTap: () => details(c, x[i])),
              );
            },
          ),
        ),
      ]);
}

Future<void> redeemCard(BuildContext c) async {
  final ctl = TextEditingController();
  final ok = await showDialog<bool>(
    context: c,
    builder: (d) => AlertDialog(
      backgroundColor: kCard,
      title: const Text('شحن ببطاقة رصيد'),
      content: TextField(
        controller: ctl,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        decoration: const InputDecoration(labelText: 'أدخل رمز البطاقة'),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('شحن')),
      ],
    ),
  );
  if (ok != true || !c.mounted) return;
  if (ctl.text.trim().length < 8) return toast(c, 'رمز البطاقة غير صحيح', err: true);
  try {
    final r = await sb.rpc('redeem_card', params: {'p_code': ctl.text.trim()}) as Map;
    if (!c.mounted) return;
    final st = r['status'];
    if (st == 'ok') {
      toast(c, 'تمت إضافة ${dzd(r['amount'])} إلى رصيدك');
    } else if (st == 'used') {
      toast(c, 'هذه البطاقة مستعملة مسبقاً', err: true);
    } else if (st == 'locked') {
      toast(c, 'محاولات خاطئة كثيرة، حاول بعد 15 دقيقة', err: true);
    } else {
      toast(c, 'رمز البطاقة غير صحيح', err: true);
    }
  } catch (e) {
    if (c.mounted) toast(c, errMsg(e), err: true);
  }
}

class WalletTab extends StatelessWidget {
  const WalletTab({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        ProfileStream(builder: (c, p) => Padding(padding: const EdgeInsets.all(16), child: balanceCard(p['balance']))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(onPressed: () => redeemCard(context), icon: const Icon(Icons.card_giftcard), label: const Text('شحن ببطاقة رصيد')),
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16),
          child: Align(alignment: AlignmentDirectional.centerStart, child: Text('سجل المعاملات', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: LiveList(
            make: () => sb.from('wallet_tx').stream(primaryKey: ['id']).eq('user_id', sb.auth.currentUser!.id).order('created_at', ascending: false),
            empty: 'لا توجد معاملات',
            builder: (c, l) => ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: l.length,
              itemBuilder: (c, i) => txTile(l[i]),
            ),
          ),
        ),
      ]);
}

Widget txTile(Json t, {String? phone}) {
  final a = (t['amount'] as num?) ?? 0;
  final pos = a > 0;
  return box(
    child: Row(children: [
      CircleAvatar(
        backgroundColor: (pos ? Colors.green : kRed).withOpacity(.15),
        child: Icon(pos ? Icons.arrow_downward : Icons.arrow_upward, color: pos ? Colors.green : kRed),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${t['description'] ?? ''}', style: const TextStyle(fontWeight: FontWeight.bold)),
          if (phone != null) Text(phone, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          Text('${fmtDate(t['created_at'])}  •  ${t['status'] == 'completed' ? 'ناجحة' : t['status']}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]),
      ),
      Text('${pos ? '+' : '-'}${dzd(a.abs())}', style: TextStyle(color: pos ? Colors.green : kRed, fontWeight: FontWeight.bold)),
    ]),
  );
}

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});
  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final nameC = TextEditingController();
  bool init = false, busy = false;

  Future<void> save() async {
    final n = nameC.text.trim();
    if (n.isEmpty) return toast(context, 'أدخل اسمك', err: true);
    setState(() => busy = true);
    await run(context, () async {
      await sb.from('profiles').update({'name': n}).eq('id', sb.auth.currentUser!.id);
    }, ok: 'تم حفظ الاسم');
    if (mounted) setState(() => busy = false);
  }

  Future<void> changePassword() async {
    final pc = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: kCard,
        title: const Text('تغيير كلمة المرور'),
        content: TextField(controller: pc, obscureText: true, decoration: const InputDecoration(labelText: 'كلمة المرور الجديدة (6 أحرف على الأقل)')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('حفظ')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (pc.text.length < 6) return toast(context, '6 أحرف على الأقل', err: true);
    await run(context, () async {
      await sb.auth.updateUser(UserAttributes(password: pc.text));
    }, ok: 'تم تغيير كلمة المرور');
  }

  @override
  Widget build(BuildContext context) => ProfileStream(
        builder: (c, p) {
          if (!init) {
            nameC.text = '${p['name'] ?? ''}';
            init = true;
          }
          return ListView(padding: const EdgeInsets.all(16), children: [
            const Center(child: CircleAvatar(radius: 40, backgroundColor: kRed, child: Icon(Icons.person, size: 44, color: Colors.white))),
            const SizedBox(height: 12),
            Center(child: Text('${p['phone']}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
            const SizedBox(height: 16),
            balanceCard(p['balance']),
            const SizedBox(height: 16),
            TextField(controller: nameC, decoration: const InputDecoration(labelText: 'الاسم', prefixIcon: Icon(Icons.badge))),
            const SizedBox(height: 12),
            ElevatedButton(onPressed: busy ? null : save, child: const Text('حفظ')),
            ValueListenableBuilder<bool>(
              valueListenable: dataSaver,
              builder: (c, v, _) => SwitchListTile(
                value: v,
                activeColor: kRed,
                title: const Text('وضع توفير البيانات'),
                subtitle: const Text('عدم تحميل صور جديدة'),
                onChanged: setDataSaver,
              ),
            ),
            if (p['is_admin'] == true) ...[
              ElevatedButton.icon(
                onPressed: () => adminMode.value = true,
                icon: const Icon(Icons.admin_panel_settings),
                label: const Text('لوحة الإدارة'),
              ),
              const SizedBox(height: 12),
            ],
            SettingsStream(
              builder: (c, m) {
                final s = (m['support'] ?? '').trim();
                if (s.isEmpty) return const SizedBox.shrink();
                return box(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: s));
                    toast(c, 'تم النسخ');
                  },
                  child: Row(children: [
                    const Icon(Icons.support_agent, color: kRed),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        const Text('التواصل مع الإدارة', style: TextStyle(color: Colors.grey, fontSize: 12)),
                        Text(s, style: const TextStyle(fontWeight: FontWeight.bold)),
                      ]),
                    ),
                    const Icon(Icons.copy, size: 18),
                  ]),
                );
              },
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: changePassword,
              icon: const Icon(Icons.key),
              label: const Text('تغيير كلمة المرور'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PrivacyPage())),
              icon: const Icon(Icons.privacy_tip_outlined),
              label: const Text('سياسة الخصوصية'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48), foregroundColor: kRed, side: const BorderSide(color: kRed)),
              onPressed: () async {
                if (await confirm(context, 'تسجيل الخروج', 'هل تريد تسجيل الخروج؟')) {
                  adminMode.value = false;
                  await sb.auth.signOut();
                }
              },
              icon: const Icon(Icons.logout),
              label: const Text('تسجيل الخروج'),
            ),
          ]);
        },
      );
}
