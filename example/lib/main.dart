// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:receipt_snap/receipt_snap.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key, this.home = const TransferPage()});

  final Widget home;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'receipt_snap',
        theme: ThemeData(colorSchemeSeed: Colors.teal),
        darkTheme: ThemeData(colorSchemeSeed: Colors.teal, brightness: Brightness.dark),
        home: home,
      );
}

/// A finished transfer. The receipt it shares looks different from the page, and is never on the screen itself.
class TransferPage extends StatelessWidget {
  const TransferPage({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transfer'),
        actions: [
          TextButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const StatementPage())),
            child: const Text('Statement'),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            Icon(Icons.check_circle, size: 72, color: Theme.of(context).colorScheme.primary),
            Text('₦ 48,500.00', style: text.headlineLarge),
            Text('Sent to Ada Obi', style: text.bodyLarge),
            const SizedBox(height: 12),
            SnapButton(label: 'Share receipt', picture: () => const Receipt()),
          ],
        ),
      ),
    );
  }
}

/// A list much taller than the screen.
class StatementPage extends StatelessWidget {
  const StatementPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('December')),
        body: ListView.builder(itemCount: 45, itemBuilder: (_, i) => Payment(i)),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: SnapButton(
            label: 'Share statement',
            picture: () => Column(children: [for (var i = 0; i < 45; i++) Payment(i)]),
          ),
        ),
      );
}

/// Takes the picture and shows it. A real app hands `snap.png` to a package such as share_plus instead.
class SnapButton extends StatefulWidget {
  const SnapButton({super.key, required this.label, required this.picture});

  final String label;
  final Widget Function() picture;

  @override
  State<SnapButton> createState() => _SnapButtonState();
}

class _SnapButtonState extends State<SnapButton> {
  bool _busy = false;

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final snap = await snapWidget(context, widget.picture());
      // Flutter squashes an image taller than the graphics chip can show, so a tall one is shown a little smaller.
      final image = ResizeImage(MemoryImage(snap.png), width: 800);
      if (mounted) await precacheImage(image, context);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => Preview(snap, image),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        onPressed: _busy ? null : _share,
        icon: const Icon(Icons.ios_share),
        label: Text(widget.label),
      );
}

class Preview extends StatelessWidget {
  const Preview(this.snap, this.image, {super.key});

  final Snap snap;
  final ImageProvider image;

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
        widthFactor: 1,
        heightFactor: 0.9,
        child: Column(
          children: [
            Text('PNG, ${snap.width} × ${snap.height} pixels', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 32),
                child: DecoratedBox(
                  decoration: const BoxDecoration(boxShadow: [BoxShadow(blurRadius: 16, color: Color(0x33000000))]),
                  child: Image(image: image, semanticLabel: 'The picture'),
                ),
              ),
            ),
          ],
        ),
      );
}

/// Always dark on white, as a receipt is.
class Receipt extends StatelessWidget {
  const Receipt({super.key});

  static const _rows = [
    ('To', 'Ada Obi'),
    ('Bank', 'Zenith Bank'),
    ('Account', '•••• 4821'),
    ('Fee', '₦ 25.00'),
    ('Date', '30 Dec 2026, 14:05'),
    ('Reference', 'TRF-90211-7746'),
  ];

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.white,
        child: DefaultTextStyle.merge(
          style: const TextStyle(color: Color(0xFF1B1B1F), fontSize: 16),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              children: [
                const Icon(Icons.eco, size: 44, color: Colors.teal),
                const SizedBox(height: 8),
                const Text('Greenleaf Bank', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 28),
                const Text('Transfer successful', style: TextStyle(color: Colors.teal)),
                const Text('₦ 48,500.00', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w700)),
                const SizedBox(height: 20),
                for (final (name, value) in _rows) ...[
                  const Divider(color: Color(0xFFE3E3E8), height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Text(name, style: const TextStyle(color: Color(0xFF6B6B76))),
                        const SizedBox(width: 16),
                        Expanded(child: Text(value, textAlign: TextAlign.end)),
                      ],
                    ),
                  ),
                ],
                const Divider(color: Color(0xFFE3E3E8), height: 1),
                const SizedBox(height: 24),
                const Text('Thank you for banking with us', style: TextStyle(color: Color(0xFF6B6B76), fontSize: 13)),
              ],
            ),
          ),
        ),
      );
}

class Payment extends StatelessWidget {
  const Payment(this.index, {super.key});

  final int index;

  static const _names = ['Ada Obi', 'Bright Foods', 'City Power', 'Tunde Bello', 'Metro Rides', 'Salary'];

  @override
  Widget build(BuildContext context) {
    final name = _names[index % _names.length];
    final paidIn = name == 'Salary';
    return ListTile(
      leading: CircleAvatar(child: Text(name[0])),
      title: Text(name),
      subtitle: Text('${31 - index * 31 ~/ 45} December'),
      trailing: Text(
        '${paidIn ? '+' : '−'} ₦ ${(index * 37 % 90 + 10) * (paidIn ? 10 : 1)},${index * 7 % 9}50.00',
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: paidIn ? Colors.teal : null),
      ),
    );
  }
}
