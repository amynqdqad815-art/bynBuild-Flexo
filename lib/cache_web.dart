import 'package:flutter/material.dart';

List<Map<String, dynamic>> _offers = [];
void saveOffers(List<Map<String, dynamic>> l) => _offers = List.of(l);
List<Map<String, dynamic>> loadOffers() => _offers;

final dataSaver = ValueNotifier<bool>(false);
void setDataSaver(bool v) => dataSaver.value = v;

class CachedImg extends StatelessWidget {
  final String? url;
  final double h;
  const CachedImg({super.key, required this.url, required this.h});
  @override
  Widget build(BuildContext context) {
    final ph = Container(height: h, width: double.infinity, color: const Color(0xFF2A2A2A), child: const Icon(Icons.wifi, size: 48, color: Color(0xFFE50914)));
    return ValueListenableBuilder<bool>(
      valueListenable: dataSaver,
      builder: (c, ds, _) {
        final u = url;
        if (ds || u == null || u.isEmpty) return ph;
        return Image.network(
          u,
          height: h,
          width: double.infinity,
          fit: BoxFit.cover,
          webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
          errorBuilder: (_, __, ___) => ph,
          loadingBuilder: (c, w, p) => p == null ? w : SizedBox(height: h, child: const Center(child: CircularProgressIndicator(color: Color(0xFFE50914)))),
        );
      },
    );
  }
}
