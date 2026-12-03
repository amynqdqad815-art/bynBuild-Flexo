import 'package:flutter/material.dart';
import 'cache.dart';
import 'main.dart';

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

class OffersTab extends StatelessWidget {
  const OffersTab({super.key});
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
        Expanded(
          child: LiveList(
            make: () => sb.from('offers').stream(primaryKey: ['id']).eq('status', 'active').order('price'),
            empty: 'لا توجد عروض متاحة حالياً',
            cached: loadOffers,
            builder: (c, l) {
              saveOffers(l);
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                itemCount: l.length,
                itemBuilder: (c, i) => OfferCard(l[i]),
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

class OfferCard extends StatelessWidget {
  final Json o;
  const OfferCard(this.o, {super.key});

  Future<void> order(BuildContext c) async {
    final ctl = TextEditingController(text: myPhone());
    final ok = await showDialog<bool>(
      context: c,
      builder: (d) => AlertDialog(
        backgroundColor: kCard,
        title: Text('طلب ${o['title']}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('السعر: ${dzd(o['price'])}', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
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
          ElevatedButton(onPressed: () => Navigator.pop(d, true), child: const Text('تأكيد الطلب')),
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

class OrdersTab extends StatelessWidget {
  const OrdersTab({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        const Padding(padding: EdgeInsets.all(16), child: Text('طلباتي', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
        Expanded(
          child: LiveList(
            make: () => sb.from('orders').stream(primaryKey: ['id']).eq('user_id', sb.auth.currentUser!.id).order('created_at', ascending: false),
            empty: 'لا توجد طلبات بعد',
            builder: (c, l) => ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              itemCount: l.length,
              itemBuilder: (c, i) => orderTile(l[i]),
            ),
          ),
        ),
      ]);
}

class WalletTab extends StatelessWidget {
  const WalletTab({super.key});
  @override
  Widget build(BuildContext context) => Column(children: [
        ProfileStream(builder: (c, p) => Padding(padding: const EdgeInsets.all(16), child: balanceCard(p['balance']))),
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
