import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

Directory _dir() {
  final d = Directory('${Directory.systemTemp.path}/flexo_cache');
  if (!d.existsSync()) d.createSync(recursive: true);
  return d;
}

File _f(String n) => File('${_dir().path}/$n');

void saveOffers(List<Map<String, dynamic>> l) {
  try {
    _f('offers.json').writeAsStringSync(jsonEncode(l));
  } catch (_) {}
}

List<Map<String, dynamic>> loadOffers() {
  try {
    final f = _f('offers.json');
    if (!f.existsSync()) return [];
    return (jsonDecode(f.readAsStringSync()) as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  } catch (_) {
    return [];
  }
}

bool _flag() {
  try {
    return _f('datasaver').existsSync();
  } catch (_) {
    return false;
  }
}

final dataSaver = ValueNotifier<bool>(_flag());

void setDataSaver(bool v) {
  try {
    if (v) {
      _f('datasaver').writeAsStringSync('1');
    } else if (_f('datasaver').existsSync()) {
      _f('datasaver').deleteSync();
    }
  } catch (_) {}
  dataSaver.value = v;
}

String _name(String u) {
  var h = 2166136261;
  for (final b in utf8.encode(u)) {
    h = ((h ^ b) * 16777619) & 0xFFFFFFFF;
  }
  return '${h.toRadixString(16)}_${u.length}.img';
}

Future<File?> fetchImage(String url) async {
  final f = _f(_name(url));
  if (f.existsSync()) return f;
  final c = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  try {
    final r = await (await c.getUrl(Uri.parse(url))).close().timeout(const Duration(seconds: 20));
    if (r.statusCode != 200 || r.headers.contentType?.primaryType != 'image') return null;
    final bytes = await consolidateHttpClientResponseBytes(r);
    if (bytes.isEmpty) return null;
    await f.writeAsBytes(bytes);
    return f;
  } catch (_) {
    return null;
  } finally {
    c.close();
  }
}

class CachedImg extends StatefulWidget {
  final String? url;
  final double h;
  const CachedImg({super.key, required this.url, required this.h});
  @override
  State<CachedImg> createState() => _CachedImgState();
}

class _CachedImgState extends State<CachedImg> {
  Future<File?>? _fut;

  @override
  void didUpdateWidget(CachedImg old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _fut = null;
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.h;
    final ph = Container(height: h, width: double.infinity, color: const Color(0xFF2A2A2A), child: const Icon(Icons.wifi, size: 48, color: Color(0xFFE50914)));
    Widget img(File f) => Image.file(f, height: h, width: double.infinity, fit: BoxFit.cover, errorBuilder: (_, __, ___) => ph);
    return ValueListenableBuilder<bool>(
      valueListenable: dataSaver,
      builder: (c, ds, _) {
        final u = widget.url;
        if (u == null || u.isEmpty) return ph;
        final f = _f(_name(u));
        if (f.existsSync()) return img(f);
        if (ds) return ph;
        return FutureBuilder<File?>(
          future: _fut ??= fetchImage(u),
          builder: (c, s) {
            if (s.connectionState != ConnectionState.done) {
              return SizedBox(height: h, child: const Center(child: CircularProgressIndicator(color: Color(0xFFE50914))));
            }
            return s.data == null ? ph : img(s.data!);
          },
        );
      },
    );
  }
}
