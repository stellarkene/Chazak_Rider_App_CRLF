import 'package:flutter/material.dart';
import 'package:signature/signature.dart';

import 'api.dart';

class SignaturePage extends StatefulWidget {
  final int deliveryId;
  final Map<String, dynamic> payload;

  const SignaturePage({super.key, required this.deliveryId, required this.payload});

  @override
  State<SignaturePage> createState() => _SignaturePageState();
}

class _SignaturePageState extends State<SignaturePage> {
  final _controller = SignatureController(
    penStrokeWidth: 3,
    penColor: Colors.black,
    exportBackgroundColor: Colors.white,
  );
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _submit() async {
    if (_controller.isEmpty) {
      _toast('The receiver must sign first');
      return;
    }

    setState(() => _sending = true);
    try {
      final png = await _controller.toPngBytes();
      if (png == null) throw Exception('Could not read the signature');

      await Api.uploadSignature(widget.deliveryId, png);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (e) {
      _toast(errorMessage(e));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payload;

    return Scaffold(
      appBar: AppBar(title: const Text('Receiver signature')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.inventory_2),
                title: Text('${p['product_name']} (${p['product_code']})'),
                subtitle: Text('${p['municipality']}, ${p['city']}\nRef: ${p['ref']}'),
                isThreeLine: true,
              ),
            ),
            const SizedBox(height: 12),
            const Text('Receiver signs below', style: TextStyle(color: Colors.grey)),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Signature(controller: _controller, backgroundColor: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _sending ? null : _controller.clear,
                    child: const Text('Clear'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: _sending ? null : _submit,
                    child: Text(_sending ? 'Sending...' : 'Confirm delivery'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}