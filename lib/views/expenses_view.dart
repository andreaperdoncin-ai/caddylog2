import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../state/app_state.dart';
import '../utils/numbers.dart';
import '../widgets/add_expense_sheet.dart';

enum ExpenseFilter { elettrico, benzina, altre }

/// Storico di tutte le spese, con filtro Elettrico / Benzina / Altre spese.
/// Swipe a destra = modifica, swipe a sinistra = elimina (con conferma).
class ExpensesView extends StatefulWidget {
  final AppState appState;
  const ExpensesView({super.key, required this.appState});

  @override
  State<ExpensesView> createState() => _ExpensesViewState();
}

class _ExpensesViewState extends State<ExpensesView> {
  ExpenseFilter _filter = ExpenseFilter.elettrico;

  bool _matches(Map<String, dynamic> r) {
    switch (_filter) {
      case ExpenseFilter.elettrico:
        return r['category'] == 'ricarica';
      case ExpenseFilter.benzina:
        return r['category'] == 'carburante';
      case ExpenseFilter.altre:
        return r['category'] != 'ricarica' && r['category'] != 'carburante';
    }
  }

  String get _emptyMessage => switch (_filter) {
        ExpenseFilter.elettrico => 'Nessuna ricarica registrata.',
        ExpenseFilter.benzina => 'Nessun rifornimento registrato.',
        ExpenseFilter.altre => 'Nessuna spesa registrata.',
      };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spese', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<ExpenseFilter>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: ExpenseFilter.elettrico, icon: Icon(Icons.bolt), label: Text('Elettrico')),
                  ButtonSegment(value: ExpenseFilter.benzina, icon: Icon(Icons.local_gas_station), label: Text('Benzina')),
                  ButtonSegment(value: ExpenseFilter.altre, icon: Icon(Icons.receipt_long), label: Text('Altre spese')),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ),
          ),
        ),
      ),
      body: ListenableBuilder(
        listenable: widget.appState,
        builder: (context, child) {
          final records = widget.appState.records.where(_matches).toList();

          if (records.isEmpty) {
            return Center(child: Text(_emptyMessage, style: const TextStyle(color: Colors.grey, fontSize: 16)));
          }

          // Lista piatta: intestazione del mese (con subtotale) seguita dai suoi record
          final monthTotals = <String, double>{};
          for (final r in records) {
            final key = _monthKey(r['date'] as DateTime);
            monthTotals[key] = (monthTotals[key] ?? 0) + ((r['totalCost'] as num?)?.toDouble() ?? 0);
          }
          final entries = <Object>[];
          String? current;
          for (final r in records) {
            final key = _monthKey(r['date'] as DateTime);
            if (key != current) {
              current = key;
              entries.add(r['date'] as DateTime);
            }
            entries.add(r);
          }

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            itemCount: entries.length,
            itemBuilder: (context, index) {
              final e = entries[index];
              if (e is DateTime) return _buildMonthHeader(e, monthTotals[_monthKey(e)] ?? 0);
              final r = e as Map<String, dynamic>;
              return switch (_filter) {
                ExpenseFilter.elettrico => _buildElectricTile(context, r),
                ExpenseFilter.benzina => _buildFuelTile(context, r),
                ExpenseFilter.altre => _buildOtherTile(context, r),
              };
            },
          );
        },
      ),
    );
  }

  String _monthKey(DateTime d) => '${d.year}-${d.month}';

  Widget _buildMonthHeader(DateTime month, double total) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      child: Row(
        children: [
          Text(DateFormat('MMMM yyyy', 'it_IT').format(month).toUpperCase(),
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2, color: Colors.grey)),
          const Spacer(),
          Text(fmtEur(total), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.grey)),
        ],
      ),
    );
  }

  // --- RIGHE DELLE SINGOLE SPESE ---

  Widget _buildElectricTile(BuildContext context, Map<String, dynamic> r) {
    final isCasa = r['type'] == 'Domestica' || r['type'] == null;
    final color = isCasa ? Colors.green : Colors.blue;
    final provider = isCasa ? 'Casa' : (r['provider'] ?? 'Sconosciuto');
    final kwh = (r['kwh'] as num?)?.toDouble() ?? 0.0;
    final cost = (r['totalCost'] as num?)?.toDouble() ?? 0.0;
    final date = DateFormat('dd MMM yyyy', 'it_IT').format(r['date'] as DateTime);

    return _swipeable(
      context,
      r,
      description: 'Ricarica $provider del $date, ${fmtEur(cost)}',
      child: _card(
        context,
        r,
        color: color,
        icon: isCasa ? Icons.home : Icons.ev_station,
        title: provider,
        subtitle: '$date\n${fmtNum(kwh, 1)} kWh${kwh > 0 ? ' · ${fmtEur(cost / kwh)}/kWh' : ''}',
        cost: cost,
      ),
    );
  }

  Widget _buildFuelTile(BuildContext context, Map<String, dynamic> r) {
    final cost = (r['totalCost'] as num?)?.toDouble() ?? 0.0;
    final liters = (r['liters'] as num?)?.toDouble() ?? 0.0;
    final pricePerLiter = liters > 0 ? cost / liters : 0.0;
    final date = DateFormat('dd MMM yyyy', 'it_IT').format(r['date'] as DateTime);

    return _swipeable(
      context,
      r,
      description: 'Rifornimento del $date, ${fmtEur(cost)}',
      child: _card(
        context,
        r,
        color: Colors.orange,
        icon: Icons.local_gas_station,
        title: '${fmtNum(liters, 2)} Litri',
        subtitle: '$date\n${fmtEur(pricePerLiter, 3)}/L',
        cost: cost,
      ),
    );
  }

  Widget _buildOtherTile(BuildContext context, Map<String, dynamic> r) {
    final category = r['category'] as String? ?? 'Altro';
    final cost = (r['totalCost'] as num?)?.toDouble() ?? 0.0;
    final notes = r['notes'] as String? ?? '';

    String dateString;
    if (r['startDate'] != null && r['endDate'] != null) {
      final start = DateTime.parse(r['startDate']);
      final end = DateTime.parse(r['endDate']);
      dateString = 'Valida dal ${DateFormat('dd/MM/yy').format(start)} al ${DateFormat('dd/MM/yy').format(end)}';
    } else {
      dateString = DateFormat('dd MMM yyyy', 'it_IT').format(r['date'] as DateTime);
    }

    final (IconData icon, Color color) = switch (category.toLowerCase()) {
      'autostrada' => (Icons.add_road, Colors.indigo),
      'assicurazione' => (Icons.shield, Colors.teal),
      'bollo' => (Icons.description, Colors.redAccent),
      'tagliando' => (Icons.build, Colors.blueGrey),
      _ => (Icons.receipt_long, Colors.purple),
    };

    return _swipeable(
      context,
      r,
      description: '$category, ${fmtEur(cost)}',
      child: _card(
        context,
        r,
        color: color,
        icon: icon,
        title: category,
        subtitle: notes.isEmpty ? dateString : '$dateString\n$notes',
        cost: cost,
      ),
    );
  }

  // --- COMPONENTI COMUNI ---

  void _openEdit(BuildContext context, Map<String, dynamic> r) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (ctx) => AddExpenseSheet(appState: widget.appState, recordToEdit: r),
    );
  }

  Widget _card(BuildContext context, Map<String, dynamic> r,
      {required Color color, required IconData icon, required String title, required String subtitle, required double cost}) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: color.withOpacity(0.3), width: 1),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: CircleAvatar(backgroundColor: color.withOpacity(0.2), child: Icon(icon, color: color)),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        subtitle: Text(subtitle, style: const TextStyle(height: 1.4)),
        trailing: Text(fmtEur(cost), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
        onTap: () => _openEdit(context, r),
      ),
    );
  }

  Widget _swipeable(BuildContext context, Map<String, dynamic> r, {required String description, required Widget child}) {
    return Dismissible(
      key: ValueKey(r['id']),
      direction: DismissDirection.horizontal,
      background: _swipeBackground(Alignment.centerLeft, Colors.blue, Icons.edit),
      secondaryBackground: _swipeBackground(Alignment.centerRight, Colors.red, Icons.delete),
      confirmDismiss: (direction) async {
        if (direction == DismissDirection.startToEnd) {
          _openEdit(context, r);
          return false;
        }
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Conferma eliminazione'),
            content: Text('Vuoi davvero eliminare questa spesa?\n\n$description'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('ANNULLA')),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ELIMINA', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        );
        if (confirm == true) {
          widget.appState.deleteRecord(r);
          return true;
        }
        return false;
      },
      child: child,
    );
  }

  Widget _swipeBackground(Alignment alignment, Color color, IconData icon) {
    return Container(
      alignment: alignment,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(color: color.withOpacity(0.8), borderRadius: BorderRadius.circular(20)),
      child: Icon(icon, color: Colors.white),
    );
  }
}
