import 'package:flutter/material.dart';

import 'utils.dart';

/// API se data laata hai, loading/error dikhata hai, neeche kheenchne par refresh.
/// builder hamesha ListView (scroll hone wala widget) lautaye.
class ApiView extends StatefulWidget {
  const ApiView({super.key, required this.load, required this.builder});

  final Future<dynamic> Function() load;
  final Widget Function(BuildContext context, dynamic data, Future<void> Function() reload) builder;

  @override
  State<ApiView> createState() => ApiViewState();
}

class ApiViewState extends State<ApiView> {
  dynamic _data;
  Object? _error;
  bool _loading = true;
  bool _hasData = false;

  @override
  void initState() {
    super.initState();
    _fetch();
  }

  Future<void> reload() => _fetch();

  Future<void> _retry() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final d = await widget.load();
      if (!mounted) return;
      setState(() {
        _data = d;
        _hasData = true;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      if (_hasData) {
        toast(context, errText(e), error: true);
        setState(() => _loading = false);
      } else {
        setState(() {
          _error = e;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading && !_hasData) {
      return const Center(child: CircularProgressIndicator());
    }
    if (!_hasData) {
      return ErrorBox(message: errText(_error ?? 'Error'), onRetry: _retry);
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: widget.builder(context, _data, reload),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_rounded, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 14),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15)),
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Dobara Try Karein')),
            ],
          ],
        ),
      ),
    );
  }
}

class EmptyView extends StatelessWidget {
  const EmptyView({super.key, required this.text, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 24),
      child: Column(
        children: [
          Icon(icon, size: 56, color: Colors.grey.shade400),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade600, fontSize: 15)),
        ],
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? statusColor(text);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: c.withAlpha(28), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(color: c, fontWeight: FontWeight.w700, fontSize: 12)),
    );
  }
}

class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.label, required this.value, required this.icon, this.color});
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E9F2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c, size: 22),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: c)),
          ),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
        ],
      ),
    );
  }
}

/// Teen-teen stat ek line mein
class StatRow extends StatelessWidget {
  const StatRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final items = <Widget>[];
    for (var k = 0; k < children.length; k++) {
      if (k > 0) items.add(const SizedBox(width: 10));
      items.add(Expanded(child: children[k]));
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: items);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 20, 2, 10),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.margin = const EdgeInsets.only(bottom: 10)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE5E9F2)),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class KeyValue extends StatelessWidget {
  const KeyValue(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 4, child: Text(label, style: TextStyle(color: Colors.grey.shade700))),
          Expanded(
            flex: 6,
            child: Text(value.isEmpty ? '—' : value,
                textAlign: TextAlign.right, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}

class MenuItem {
  const MenuItem(this.label, this.icon, this.color, this.page);
  final String label;
  final IconData icon;
  final Color color;
  final Widget Function() page;
}

class MenuGrid extends StatelessWidget {
  const MenuGrid({super.key, required this.items, this.onReturn});
  final List<MenuItem> items;
  final VoidCallback? onReturn;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.05,
      children: [
        for (final it in items)
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () async {
                await go(context, it.page());
                onReturn?.call();
              },
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE5E9F2)),
                ),
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(color: it.color.withAlpha(30), borderRadius: BorderRadius.circular(14)),
                      child: Icon(it.icon, color: it.color, size: 26),
                    ),
                    const SizedBox(height: 8),
                    Text(it.label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.size = 44, this.photo = ''});
  final String name;
  final double size;
  final String photo;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    final fallback = CircleAvatar(
      radius: size / 2,
      backgroundColor: Colors.white,
      child: Text(initials(name), style: TextStyle(color: c, fontWeight: FontWeight.w800, fontSize: size / 2.8)),
    );
    if (photo.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, __, ___) => fallback),
    );
  }
}

/// Dashboard ke upar wala rangeen card
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.name, required this.lines, this.photo = ''});
  final String name;
  final List<String> lines;
  final String photo;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: LinearGradient(colors: [c, Color.lerp(c, Colors.black, 0.25)!]),
      ),
      child: Row(
        children: [
          Avatar(name, size: 54, photo: photo),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                for (final l in lines.where((x) => x.trim().isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text(l, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Class chunne ka dropdown (classes list API se)
class ClassDropdown extends StatelessWidget {
  const ClassDropdown({super.key, required this.classes, required this.value, required this.onChanged, this.allowAll = false, this.label = 'Class'});
  final List<dynamic> classes;
  final int? value;
  final ValueChanged<int?> onChanged;
  final bool allowAll;
  final String label;

  @override
  Widget build(BuildContext context) {
    final ids = classes.map((c) => asInt(asMap(c)['id'])).toSet();
    final safeValue = (value != null && ids.contains(value)) ? value : null;
    return DropdownButtonFormField<int?>(
      value: safeValue,
      isExpanded: true,
      decoration: InputDecoration(labelText: label, prefixIcon: const Icon(Icons.class_outlined)),
      items: [
        if (allowAll) const DropdownMenuItem<int?>(value: null, child: Text('Sabhi classes')),
        for (final c in classes)
          DropdownMenuItem<int?>(
            value: asInt(asMap(c)['id']),
            child: Text(className(asMap(c))),
          ),
      ],
      onChanged: onChanged,
    );
  }
}
