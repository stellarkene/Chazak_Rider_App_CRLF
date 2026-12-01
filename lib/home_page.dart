import 'package:flutter/material.dart';

import 'api.dart';
import 'scan_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Map<String, dynamic>>> _orders = Api.myOrders();

  Future<void> _refresh() async {
    final f = Api.myOrders();
    setState(() => _orders = f);
    try {
      await f;
    } catch (_) {
      // the FutureBuilder shows the error
    }
  }

  Future<void> _scan() async {
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const ScanPage()),
    );
    if (!mounted) return;

    _refresh();
    if (done == true) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Delivery completed ✔')));
    }
  }

  Future<void> _logout() async {
    await Api.logout();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, '/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(Api.riderName.isEmpty ? 'My deliveries' : 'Hi, ${Api.riderName}'),
        actions: [
          IconButton(onPressed: _logout, icon: const Icon(Icons.logout), tooltip: 'Log out'),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _orders,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return _Message(
                icon: Icons.cloud_off,
                text: errorMessage(snap.error!),
                action: FilledButton(onPressed: _refresh, child: const Text('Retry')),
              );
            }

            final orders = snap.data!;
            if (orders.isEmpty) {
              return const _Message(
                icon: Icons.inbox,
                text: 'No parcels assigned to you right now.\nPull down to refresh.',
              );
            }

            return ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
              itemCount: orders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (_, i) => _OrderCard(order: orders[i]),
            );
          },
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _scan,
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan parcel'),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;

  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 120, left: 24, right: 24),
      children: [
        Icon(icon, size: 56, color: Colors.grey),
        const SizedBox(height: 12),
        Text(text, textAlign: TextAlign.center),
        if (action != null) ...[
          const SizedBox(height: 16),
          Center(child: action!),
        ],
      ],
    );
  }
}

class _OrderCard extends StatelessWidget {
  final Map<String, dynamic> order;
  const _OrderCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final status = order['status'] as String;
    final (label, bg, fg) = switch (status) {
      'assigned' => ('Assigned', Colors.blue.shade50, Colors.blue.shade800),
      'in_transit' => ('In transit', Colors.orange.shade50, Colors.orange.shade800),
      _ => (status, Colors.grey.shade200, Colors.grey.shade800),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(order['tracking_no'],
                      style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: 'monospace')),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
                  child: Text(label, style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('${order['product_name']} (${order['product_code']})'),
            const SizedBox(height: 4),
            Text('${order['receiver_name']}', style: const TextStyle(color: Colors.grey)),
            Text('${order['receiver_municipality']}, ${order['receiver_city']}',
                style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}