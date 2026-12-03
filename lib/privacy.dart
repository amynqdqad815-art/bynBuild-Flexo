import 'package:flutter/material.dart';
import 'main.dart';

const _sections = <List<String>>[
  ['من نحن', 'FLEXO تطبيق لعرض وطلب عروض الإنترنت وشحن الرصيد. تشرح هذه السياسة ما نجمعه من بيانات وكيف نستعملها ونحميها.'],
  ['البيانات التي نجمعها', 'رقم الهاتف والاسم عند إنشاء الحساب.\nكلمة المرور، وتُخزَّن مشفّرة ولا يستطيع أحد قراءتها.\nرصيد محفظتك وسجل معاملاتها.\nطلباتك: العرض المختار والرقم المستهدف والمبلغ والتاريخ والحالة.\nالبطاقات التي تستعملها لشحن رصيدك.'],
  ['كيف نستعمل بياناتك', 'لتشغيل حسابك ومحفظتك، وتنفيذ طلباتك، وإظهار حالتها لك. لا نبيع بياناتك ولا نستعملها للإعلانات أو التتبع.'],
  ['التخزين والحماية', 'تُحفظ البيانات على خوادم Supabase، والاتصال بها مشفّر. كل مستخدم يرى بياناته وطلباته فقط، ولا يمكن تعديل الرصيد من داخل التطبيق، وإنما عبر عمليات آمنة على الخادم.'],
  ['من يستطيع رؤية بياناتك', 'أنت، وإدارة التطبيق فقط، وذلك لتنفيذ الطلبات وإدارة الحسابات والأرصدة. لا نشارك بياناتك مع أي طرف ثالث إلا إذا فرض القانون ذلك.'],
  ['صلاحيات الهاتف', 'يطلب التطبيق صلاحية الإنترنت فقط. لا يصل إلى موقعك ولا جهات اتصالك ولا الكاميرا ولا ملفاتك.'],
  ['البيانات المحفوظة على جهازك', 'يحفظ التطبيق نسخة مؤقتة من العروض وصورها على هاتفك لتقليل استهلاك الإنترنت. يمكنك مسحها في أي وقت من إعدادات الهاتف (مسح بيانات التطبيق).'],
  ['حقوقك', 'يمكنك تعديل اسمك وتغيير كلمة مرورك من تبويب حسابي. ويمكنك طلب حذف حسابك وبياناتك بالتواصل مع الإدارة.'],
  ['الأطفال', 'التطبيق غير موجّه للأطفال، ويُستعمل بإشراف الولي.'],
  ['التعديلات', 'قد نحدّث هذه السياسة، وسيظهر تاريخ آخر تحديث في أعلى الصفحة.'],
];

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('سياسة الخصوصية')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          const Center(child: Logo()),
          const SizedBox(height: 12),
          const Center(child: Text('آخر تحديث: 3 ديسمبر 2026', style: TextStyle(color: Colors.grey, fontSize: 12))),
          const SizedBox(height: 16),
          for (final s in _sections)
            box(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(s[0], style: const TextStyle(color: kRed, fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 6),
                Text(s[1], style: const TextStyle(height: 1.7)),
              ]),
            ),
          SettingsStream(
            builder: (c, m) {
              final s = (m['support'] ?? '').trim();
              if (s.isEmpty) return const SizedBox.shrink();
              return box(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('للتواصل', style: TextStyle(color: kRed, fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 6),
                  SelectableText(s),
                ]),
              );
            },
          ),
        ]),
      );
}
