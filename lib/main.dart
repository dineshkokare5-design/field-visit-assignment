import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const VisitLogApp());

class Visit {
  Visit({
    required this.id,
    required this.shop,
    required this.outcome,
    required this.note,
    required this.createdAt,
    this.synced = false,
  });

  final String id;
  final String shop;
  final String outcome;
  final String note;
  final DateTime createdAt;
  bool synced;

  Map<String, dynamic> toJson() => {
        'id': id,
        'shop': shop,
        'outcome': outcome,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'synced': synced,
      };

  factory Visit.fromJson(Map<String, dynamic> json) => Visit(
        id: json['id'] as String,
        shop: json['shop'] as String,
        outcome: json['outcome'] as String,
        note: json['note'] as String? ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        synced: json['synced'] as bool? ?? false,
      );
}

class VisitStore {
  static const _key = 'visits';

  Future<List<Visit>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonDecode(prefs.getString(_key) ?? '[]') as List<dynamic>;
    return json
        .map((item) => Visit.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<void> save(List<Visit> visits) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode(visits.map((visit) => visit.toJson()).toList()),
    );
  }
}

class FakeSyncService {
  final Set<String> _failedOnce = <String>{};

  Future<bool> sync(Visit visit) async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return !_failedOnce.add(visit.id);
  }
}

class VisitLogApp extends StatelessWidget {
  const VisitLogApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Field Visit Assignment',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xff176b5b)),
        useMaterial3: true,
      ),
      home: const VisitsPage(),
    );
  }
}

class VisitsPage extends StatefulWidget {
  const VisitsPage({super.key});

  @override
  State<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends State<VisitsPage> {
  final _store = VisitStore();
  final _syncService = FakeSyncService();
  List<Visit> _visits = [];
  bool _loading = true;
  final Set<String> _syncing = <String>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final visits = await _store.load();
    if (mounted) {
      setState(() {
        _visits = visits;
        _loading = false;
      });
    }
  }

  Future<void> _addVisit() async {
    final visit = await Navigator.push<Visit>(
      context,
      MaterialPageRoute(builder: (_) => const AddVisitPage()),
    );
    if (visit == null) return;
    setState(() => _visits.insert(0, visit));
    await _store.save(_visits);
    await _attemptSync(visit);
  }

  Future<void> _attemptSync(Visit visit) async {
    if (_syncing.contains(visit.id)) return;
    setState(() => _syncing.add(visit.id));
    final synced = await _syncService.sync(visit);
    if (!mounted) return;
    setState(() {
      _syncing.remove(visit.id);
      visit.synced = synced;
    });
    await _store.save(_visits);
    if (!synced && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No connection. Visit saved for retry.')),
      );
    } else if (synced && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit synced successfully')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = _visits.where((visit) => !visit.synced).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text("Today's visits", style: TextStyle(fontWeight: FontWeight.w700)),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded))],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: _visits.isEmpty
                  ? _EmptyState(onAdd: _addVisit)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                      children: [
                        if (pending > 0) _PendingBanner(count: pending),
                        const SizedBox(height: 8),
                        Text(
                          '${_visits.length} visit${_visits.length == 1 ? '' : 's'} today',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 8),
                        ..._visits.map(
                          (visit) => VisitCard(
                            visit: visit,
                            onRetry: () => _attemptSync(visit),
                          ),
                        ),
                      ],
                    ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addVisit,
        icon: const Icon(Icons.add),
        label: const Text('Log visit'),
      ),
    );
  }
}

class _PendingBanner extends StatelessWidget {
  const _PendingBanner({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: const Color(0xfffff1d8),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            const Icon(Icons.cloud_off_rounded, color: Color(0xff9a6410)),
            const SizedBox(width: 10),
            Text(
              '$count visit${count == 1 ? '' : 's'} waiting to sync',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return ListView(
      children: [
        const SizedBox(height: 150),
        const Icon(Icons.storefront_outlined, size: 64, color: Colors.grey),
        const SizedBox(height: 16),
        const Center(child: Text('No visits logged yet', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        const Center(child: Text('Your visits will stay safe on this phone.', style: TextStyle(color: Colors.grey))),
        const SizedBox(height: 20),
        Center(child: FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Log your first visit'))),
      ],
    );
  }
}

class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit, required this.onRetry});
  final Visit visit;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(visit.shop, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
                Chip(
                  avatar: Icon(visit.synced ? Icons.check_circle : Icons.schedule, size: 16, color: visit.synced ? Colors.green : Colors.orange),
                  label: Text(visit.synced ? 'Synced' : 'Pending'),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(visit.outcome, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w600)),
            if (visit.note.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(visit.note, style: const TextStyle(color: Colors.black54)),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Text(TimeOfDay.fromDateTime(visit.createdAt).format(context), style: const TextStyle(color: Colors.grey, fontSize: 12)),
                const Spacer(),
                if (!visit.synced) TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.sync, size: 16), label: const Text('Retry')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AddVisitPage extends StatefulWidget {
  const AddVisitPage({super.key});

  @override
  State<AddVisitPage> createState() => _AddVisitPageState();
}

class _AddVisitPageState extends State<AddVisitPage> {
  final _formKey = GlobalKey<FormState>();
  final _shopController = TextEditingController();
  final _noteController = TextEditingController();
  String _outcome = 'Visited';

  @override
  void dispose() {
    _shopController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
      context,
      Visit(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        shop: _shopController.text.trim(),
        outcome: _outcome,
        note: _noteController.text.trim(),
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Log a visit', style: TextStyle(fontWeight: FontWeight.w700))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Visit details', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 24),
            TextFormField(
              controller: _shopController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Shop name', hintText: 'e.g. Green Valley Market', prefixIcon: Icon(Icons.storefront_outlined)),
              validator: (value) => value == null || value.trim().isEmpty ? 'Enter a shop name' : null,
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: _outcome,
              decoration: const InputDecoration(labelText: 'Outcome', prefixIcon: Icon(Icons.fact_check_outlined)),
              items: const ['Visited', 'Follow-up needed', 'Could not reach'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
              onChanged: (value) => setState(() => _outcome = value!),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _noteController,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Note (optional)', hintText: 'Add any useful details', alignLabelWithHint: true, prefixIcon: Icon(Icons.notes_outlined)),
            ),
            const SizedBox(height: 30),
            SizedBox(height: 52, child: FilledButton.icon(onPressed: _submit, icon: const Icon(Icons.save_outlined), label: const Text('Save visit'))),
          ],
        ),
      ),
    );
  }
}
