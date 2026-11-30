import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'dart:math';
import '../state/app_state.dart';
import '../utils/numbers.dart';

class HomeView extends StatefulWidget {
  final AppState appState;
  const HomeView({super.key, required this.appState});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  DateTime _focusedMonth = DateTime.now();

  void _changeMonth(int increment) {
    setState(() {
      _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + increment);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard mensile', style: TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
        centerTitle: true,
      ),
      body: ListenableBuilder(
        listenable: widget.appState,
        builder: (context, child) {
          final records = widget.appState.records;

          // --- FILTRI DEL MESE CORRENTE ---
          final electricRecords = records.where((r) {
            final date = r['date'] as DateTime;
            return r['category'] == 'ricarica' && date.month == _focusedMonth.month && date.year == _focusedMonth.year;
          }).toList();

          final casaCost = electricRecords.where((r) => r['type'] == 'Domestica' || r['type'] == null).fold(0.0, (sum, r) => sum + ((r['totalCost'] ?? 0.0) as num));
          final pubCost = electricRecords.where((r) => r['type'] == 'Pubblica').fold(0.0, (sum, r) => sum + ((r['totalCost'] ?? 0.0) as num));

          final casaKwh = electricRecords.where((r) => r['type'] == 'Domestica' || r['type'] == null).fold(0.0, (sum, r) => sum + ((r['kwh'] ?? 0.0) as num));
          final pubKwh = electricRecords.where((r) => r['type'] == 'Pubblica').fold(0.0, (sum, r) => sum + ((r['kwh'] ?? 0.0) as num));
          final totalKwh = casaKwh + pubKwh;

          final fuelRecords = records.where((r) {
            final date = r['date'] as DateTime;
            return r['category'] == 'carburante' && date.month == _focusedMonth.month && date.year == _focusedMonth.year;
          }).toList();

          final fuelCost = fuelRecords.fold(0.0, (sum, r) => sum + ((r['totalCost'] ?? 0.0) as num));
          final fuelLiters = fuelRecords.fold(0.0, (sum, r) => sum + ((r['liters'] ?? 0.0) as num));

          final totalMonthCost = casaCost + pubCost + fuelCost;

          // Aggiungiamo un 15% di margine fittizio al massimo in modo che la barra più grande non tocchi mai il bordo destro
          final maxCost = max(1.0, max(casaCost, max(pubCost, fuelCost))) * 1.15;

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Selettore Mese
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(icon: const Icon(Icons.chevron_left), onPressed: () => _changeMonth(-1)),
                  Text(
                    DateFormat('MMMM yyyy', 'it_IT').format(_focusedMonth).toUpperCase(),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: _focusedMonth.month == DateTime.now().month && _focusedMonth.year == DateTime.now().year
                        ? null
                        : () => _changeMonth(1),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Riquadri Totali Centrati (3 colonne)
              Row(
                children: [
                  Expanded(child: _buildSummaryCard(context, 'Spesa', fmtEur(totalMonthCost, 0), Icons.account_balance_wallet, Theme.of(context).colorScheme.primary)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildSummaryCard(context, 'Energia', '${fmtNum(totalKwh, 0)} kWh', Icons.bolt, Colors.green)),
                  const SizedBox(width: 8),
                  Expanded(child: _buildSummaryCard(context, 'Benzina', '${fmtNum(fuelLiters, 0)} L', Icons.local_gas_station, Colors.orange)),
                ],
              ),
              const SizedBox(height: 32),

              // Sezione Grafico Costi (Barre)
              const Text('Ripartizione Costi', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              _buildHorizontalBar(context, 'Benzina', fuelCost, maxCost, Colors.orange, fmtEur(fuelCost)),
              const SizedBox(height: 12),
              _buildHorizontalBar(context, 'Ricarica Pubblica', pubCost, maxCost, Colors.blue, fmtEur(pubCost)),
              const SizedBox(height: 12),
              _buildHorizontalBar(context, 'Ricarica Casa', casaCost, maxCost, Colors.green, fmtEur(casaCost)),

              const SizedBox(height: 40),

              // Sezione Consumi Elettrici: barra Casa/Pubblica + dettaglio costi
              _buildElectricSection(context, casaKwh, casaCost, pubKwh, pubCost),

              const SizedBox(height: 80),
            ],
          );
        },
      ),
    );
  }

  // Widget per i 3 riquadri in alto
  Widget _buildSummaryCard(BuildContext context, String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.4),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(title, style: const TextStyle(color: Colors.grey, fontSize: 12, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
          const SizedBox(height: 4),
          // Usiamo FittedBox per evitare che numeri molto grandi vadano a capo
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900), textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }

  // Widget per la barra orizzontale
  Widget _buildHorizontalBar(BuildContext context, String label, double value, double maxValue, Color color, String valueLabel) {
    final double percentage = (value / maxValue).clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            Text(valueLabel, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          height: 12,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(6),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    width: constraints.maxWidth * percentage,
                    height: 12,
                    decoration: BoxDecoration(
                      color: value > 0 ? color : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }

  // Sezione "Consumi Elettrici": totale, barra divisa Casa/Pubblica e dettaglio per tipo
  Widget _buildElectricSection(BuildContext context, double casaKwh, double casaCost, double pubKwh, double pubCost) {
    final totalKwh = casaKwh + pubKwh;
    final totalCost = casaCost + pubCost;
    final emptyColor = Theme.of(context).colorScheme.surfaceContainerHighest;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text('Consumi Elettrici', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const Spacer(),
            Text('${fmtNum(totalKwh, 0)} kWh', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ],
        ),
        const SizedBox(height: 16),
        if (totalKwh == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text('Nessuna ricarica in questo mese.', style: TextStyle(color: Colors.grey)),
          )
        else ...[
          // Barra divisa in proporzione ai kWh
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 16,
              child: Row(
                children: [
                  if (casaKwh > 0) Expanded(flex: (casaKwh * 100).round(), child: Container(color: Colors.green)),
                  if (casaKwh > 0 && pubKwh > 0) Container(width: 2, color: emptyColor),
                  if (pubKwh > 0) Expanded(flex: (pubKwh * 100).round(), child: Container(color: Colors.blue)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Text('Casa ${fmtNum(casaKwh / totalKwh * 100, 0)}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.green)),
              const Spacer(),
              Text('Pubblica ${fmtNum(pubKwh / totalKwh * 100, 0)}%', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue)),
            ],
          ),
          const SizedBox(height: 16),
          _buildElectricRow('Casa', casaKwh, casaCost, Colors.green),
          const SizedBox(height: 12),
          _buildElectricRow('Pubblica', pubKwh, pubCost, Colors.blue),
          const Divider(height: 28),
          Row(
            children: [
              const Text('Media del mese', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey)),
              const Spacer(),
              Text('${fmtEur(totalCost / totalKwh)}/kWh', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildElectricRow(String label, double kwh, double cost, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Container(width: 12, height: 12, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              Text(kwh > 0 ? 'media ${fmtEur(cost / kwh)}/kWh' : 'nessuna ricarica',
                  style: const TextStyle(fontSize: 12, color: Colors.grey)),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('${fmtNum(kwh, 1)} kWh', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900)),
            Text(fmtEur(cost), style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ],
    );
  }
}
