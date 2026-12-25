import 'package:flutter/material.dart';

import 'tool_catalog.dart';

/// 100-tools catalog screen (iPhone full screen, iPad console panel).
/// Same data as docs/100-TOOLS.md; status is honest: LIVE / CODE /
/// NEW / ROADMAP. Tapping a gateway tool fills the ask box with a
/// ready prompt via [onPick]; roadmap items are labelled, not hidden.
class ToolsScreen extends StatefulWidget {
  final void Function(String prompt)? onPick;
  const ToolsScreen({super.key, this.onPick});

  @override
  State<ToolsScreen> createState() => _ToolsScreenState();
}

class _ToolsScreenState extends State<ToolsScreen> {
  String _query = '';
  String _status = 'ALL';

  static const _statuses = ['ALL', 'LIVE', 'CODE', 'NEW', 'ROADMAP'];

  Color _color(String status) => switch (status) {
        'LIVE' => Colors.greenAccent,
        'NEW' => Colors.cyanAccent,
        'CODE' => Colors.amberAccent,
        _ => Colors.grey,
      };

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final shown = kToolCatalog
        .where((t) => _status == 'ALL' || t.status == _status)
        .where((t) =>
            q.isEmpty ||
            t.name.contains(q) ||
            t.category.toLowerCase().contains(q) ||
            t.blurb.toLowerCase().contains(q))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text('100 Tools (${shown.length})')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Search tools',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                for (final s in _statuses)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s),
                      selected: _status == s,
                      onSelected: (_) => setState(() => _status = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: ListView.builder(
              itemCount: shown.length,
              itemBuilder: (context, i) {
                final t = shown[i];
                return ListTile(
                  dense: true,
                  title: Text(t.name),
                  subtitle: Text('${t.category} — ${t.blurb}'),
                  trailing: Chip(
                    label: Text(t.status,
                        style: TextStyle(color: _color(t.status))),
                    visualDensity: VisualDensity.compact,
                  ),
                  onTap: widget.onPick == null || t.status == 'ROADMAP'
                      ? null
                      : () => widget.onPick!('Use ${t.name}: '),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact iPad console panel: counts + first tools per status.
/// Full catalog opens via [ToolsScreen]; this panel keeps the wide
/// layout glanceable next to ask/answer.
class ToolsConsolePanel extends StatelessWidget {
  final VoidCallback? onOpen;
  const ToolsConsolePanel({super.key, this.onOpen});

  @override
  Widget build(BuildContext context) {
    int count(String s) => kToolCatalog.where((t) => t.status == s).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('100 Tools & Functions',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 8),
            Text('${count('LIVE')} LIVE · ${count('CODE')} CODE · '
                '${count('NEW')} NEW · ${count('ROADMAP')} ROADMAP'),
            const SizedBox(height: 8),
            const Text(
              'Gateway tools: 27 model-callable (4 core + 23 toolpack). '
              'Status is honest — roadmap is labelled, never hidden.',
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onOpen,
              icon: const Icon(Icons.build),
              label: const Text('Browse all 100'),
            ),
          ],
        ),
      ),
    );
  }
}
