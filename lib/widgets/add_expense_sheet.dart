import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../state/app_state.dart';
import '../utils/numbers.dart';

enum AddStep { menu, form }
enum ActionType { casa, pubblica, benzina, spese }

class AddExpenseSheet extends StatefulWidget {
  final AppState appState;
  final Map<String, dynamic>? recordToEdit;

  const AddExpenseSheet({
    super.key,
    required this.appState,
    this.recordToEdit,
  });

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  AddStep _currentStep = AddStep.menu;
  ActionType? _selectedAction;

  DateTime _selectedDate = DateTime.now();
  DateTime _startDate = DateTime.now();
  DateTime _endDate = DateTime(DateTime.now().year + 1, DateTime.now().month, DateTime.now().day);

  // Controller Elettrico
  final _kwhCtrl = TextEditingController();
  final _kwPriceCtrl = TextEditingController();
  String? _selectedProvider;

  // Controller Benzina
  final _fuelTotalCostCtrl = TextEditingController();
  final _literPriceCtrl = TextEditingController(text: '1,80');

  // Controller Spese
  final _totalCostCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _selectedExpenseCategory;

  // Messaggio mostrato se i valori inseriti non sono validi
  String? _error;

  @override
  void initState() {
    super.initState();
    _kwPriceCtrl.text = fmtInput(widget.appState.homePrice, minDecimals: 2);

    if (widget.appState.providers.isNotEmpty) {
      _selectedProvider = widget.appState.providers.first['name'] as String;
    }
    
    // Priorità ad Autostrada
    _selectedExpenseCategory = 'Autostrada';

    // Se siamo in modifica, saltiamo il menu e andiamo dritti al form
    if (widget.recordToEdit != null) {
      _currentStep = AddStep.form;
      final r = widget.recordToEdit!;
      _selectedDate = r['date'] ?? DateTime.now();

      if (r['category'] == 'ricarica') {
        if (r['type'] == 'Domestica') {
          _selectedAction = ActionType.casa;
        } else {
          _selectedAction = ActionType.pubblica;
          final prov = r['provider'] as String?;
          // Se il gestore non esiste più nelle opzioni, evita il crash del menu a tendina
          _selectedProvider = widget.appState.providers.any((p) => p['name'] == prov) ? prov : null;
        }
        final kwh = (r['kwh'] as num?) ?? 0;
        _kwhCtrl.text = fmtInput(kwh);
        if (kwh > 0) _kwPriceCtrl.text = fmtInput(r['totalCost'] / kwh, minDecimals: 2);
      } else if (r['category'] == 'carburante') {
        _selectedAction = ActionType.benzina;
        _fuelTotalCostCtrl.text = fmtInput(r['totalCost'], minDecimals: 2, maxDecimals: 2);
        _literPriceCtrl.text = fmtInput(r['totalCost'] / (r['liters'] ?? 1), minDecimals: 2);
      } else {
        _selectedAction = ActionType.spese;
        _selectedExpenseCategory = r['category'] as String?;
        _totalCostCtrl.text = fmtInput(r['totalCost'], minDecimals: 2, maxDecimals: 2);
        _notesCtrl.text = r['notes'] ?? '';
        if (r['startDate'] != null) _startDate = DateTime.parse(r['startDate']);
        if (r['endDate'] != null) _endDate = DateTime.parse(r['endDate']);
      }
    } else {
      // Setup default dates for new "Altre Spese"
      _startDate = widget.appState.carPurchaseDate;
      _endDate = DateTime.now();
    }
  }

  void _saveRecord() {
    Map<String, dynamic> record = {'date': _selectedDate};

    try {
      if (_selectedAction == ActionType.casa || _selectedAction == ActionType.pubblica) {
        double kwh = parseNumber(_kwhCtrl.text) ?? 0;
        double price = parseNumber(_kwPriceCtrl.text) ?? 0;
        if (kwh <= 0 || price <= 0) {
          setState(() => _error = 'Controlla kWh e prezzo (es. 12,5 e 0,40)');
          return;
        }

        record['category'] = 'ricarica';
        record['kwh'] = kwh;
        record['totalCost'] = kwh * price;

        if (_selectedAction == ActionType.casa) {
          record['type'] = 'Domestica';
          record['provider'] = 'Casa';
        } else {
          record['type'] = 'Pubblica';
          record['provider'] = _selectedProvider;
        }

      } else if (_selectedAction == ActionType.benzina) {
        double total = parseNumber(_fuelTotalCostCtrl.text) ?? 0;
        double price = parseNumber(_literPriceCtrl.text) ?? 0;
        if (total <= 0 || price <= 0) {
          setState(() => _error = 'Controlla totale e prezzo al litro (es. 40 e 1,85)');
          return;
        }

        record['category'] = 'carburante';
        record['totalCost'] = total;
        record['liters'] = total / price;

      } else if (_selectedAction == ActionType.spese) {
        double total = parseNumber(_totalCostCtrl.text) ?? 0;
        if (total <= 0) {
          setState(() => _error = 'Controlla il costo totale (es. 94,20)');
          return;
        }

        record['category'] = _selectedExpenseCategory ?? 'Altro';
        record['totalCost'] = total;
        record['notes'] = _notesCtrl.text;

        final selectedCatMap = widget.appState.expenseCategories.firstWhere(
                (c) => c['name'] == _selectedExpenseCategory,
            orElse: () => {'name': '', 'type': 'puntuale'}
        );
        final catType = selectedCatMap['type'] ?? 'puntuale';

        if (catType == 'annuale') {
          record['startDate'] = _startDate.toIso8601String();
          record['endDate'] = _endDate.toIso8601String();
          record['date'] = _startDate;
        } else if (catType == 'mensile') {
          record['date'] = DateTime(_selectedDate.year, _selectedDate.month, 1);
        } else if (catType == 'intervallo') {
          record['startDate'] = _startDate.toIso8601String();
          record['endDate'] = _endDate.toIso8601String();
          record['date'] = _endDate;
        }
      }

      if (widget.recordToEdit != null) {
        widget.appState.updateRecord(widget.recordToEdit!, record);
      } else {
        widget.appState.addRecord(record);
      }
      Navigator.pop(context);
    } catch (e) {
      debugPrint('Errore salvataggio: $e');
    }
  }

  Widget _buildMenu() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Cosa vuoi aggiungere?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
        const SizedBox(height: 24),
        _buildMenuCard('Ricarica Casa', '${fmtEur(widget.appState.homePrice)}/kWh', Icons.home, Colors.green, ActionType.casa),
        const SizedBox(height: 12),
        _buildMenuCard('Ricarica Pubblica', widget.appState.providers.map((p) => p['name']).join(', '), Icons.ev_station, Colors.blue, ActionType.pubblica),
        const SizedBox(height: 12),
        _buildMenuCard('Rifornimento Benzina', 'Importo pagato e prezzo al litro', Icons.local_gas_station, Colors.orange, ActionType.benzina),
        const SizedBox(height: 12),
        _buildMenuCard('Altre Spese', widget.appState.expenseCategories.map((c) => c['name']).join(', '), Icons.receipt_long, Colors.purple, ActionType.spese),
      ],
    );
  }

  Widget _buildMenuCard(String title, String subtitle, IconData icon, MaterialColor color, ActionType action) {
    return InkWell(
      onTap: () {
        setState(() {
          _selectedAction = action;
          _currentStep = AddStep.form;
          _error = null;
          // Imposta i prezzi di default in base all'azione
          if (action == ActionType.casa) {
            _kwPriceCtrl.text = fmtInput(widget.appState.homePrice, minDecimals: 2);
          } else if (action == ActionType.pubblica) {
            final prov = widget.appState.providers.firstWhere(
                (p) => p['name'] == _selectedProvider,
                orElse: () => {'defaultPrice': 0.0});
            if (prov['defaultPrice'] > 0) {
              _kwPriceCtrl.text = fmtInput(prov['defaultPrice'], minDecimals: 2);
            }
          }
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5), width: 1.5),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: color.withOpacity(0.2),
              child: Icon(icon, size: 24, color: color.shade300),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  const SizedBox(height: 2),
                  Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: Colors.grey)),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: color.shade300),
          ],
        ),
      ),
    );
  }

  Widget _buildForm() {
    String title = '';
    Widget formFields = const SizedBox();

    switch (_selectedAction) {
      case ActionType.casa:
        title = 'Ricarica Casa';
        formFields = Column(
          children: [
            _buildNumberField('kWh Erogati', _kwhCtrl, autofocus: true),
            const SizedBox(height: 16),
            _buildNumberField('Costo Stimato (€/kWh)', _kwPriceCtrl),
            const SizedBox(height: 8),
            _buildDateSelector(),
          ],
        );
        break;
      case ActionType.pubblica:
        title = 'Ricarica Pubblica';
        final providers = widget.appState.providers.map((p) => p['name'] as String).toList();
        formFields = Column(
          children: [
            DropdownButtonFormField<String>(
              value: _selectedProvider,
              decoration: InputDecoration(labelText: 'Gestore', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
              items: providers.map((p) => DropdownMenuItem<String>(value: p, child: Text(p, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
              onChanged: (val) {
                setState(() {
                  _selectedProvider = val;
                  final prov = widget.appState.providers.firstWhere((p) => p['name'] == val, orElse: () => {'defaultPrice': 0.0});
                  if (prov['defaultPrice'] > 0) _kwPriceCtrl.text = fmtInput(prov['defaultPrice'], minDecimals: 2);
                });
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(child: _buildNumberField('kWh', _kwhCtrl, autofocus: true)),
                const SizedBox(width: 16),
                Expanded(child: _buildNumberField('€/kWh', _kwPriceCtrl)),
              ],
            ),
            const SizedBox(height: 8),
            _buildDateSelector(),
          ],
        );
        break;
      case ActionType.benzina:
        title = 'Rifornimento';
        formFields = Column(
          children: [
            Row(
              children: [
                Expanded(child: _buildNumberField('Totale (€)', _fuelTotalCostCtrl, autofocus: true)),
                const SizedBox(width: 16),
                Expanded(child: _buildNumberField('€/Litro', _literPriceCtrl)),
              ],
            ),
            const SizedBox(height: 8),
            _buildDateSelector(),
          ],
        );
        break;
      case ActionType.spese:
        title = 'Altre Spese';
        final selectedCatMap = widget.appState.expenseCategories.firstWhere(
                (c) => c['name'] == _selectedExpenseCategory,
            orElse: () => {'name': '', 'type': 'puntuale'}
        );
        final catType = selectedCatMap['type'] ?? 'puntuale';

        formFields = Column(
          children: [
            DropdownButtonFormField<String>(
              value: _selectedExpenseCategory,
              decoration: InputDecoration(labelText: 'Categoria', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
              items: widget.appState.expenseCategories.map((c) => DropdownMenuItem<String>(
                  value: c['name'] as String, child: Text(c['name'] as String, style: const TextStyle(fontWeight: FontWeight.bold)))).toList(),
              onChanged: (val) => setState(() {
                _selectedExpenseCategory = val;
                if (val == 'Assicurazione' || val == 'Bollo') {
                  _endDate = DateTime(_startDate.year + 1, _startDate.month, _startDate.day - 1);
                } else if (val == 'Tagliando') {
                  _startDate = widget.appState.carPurchaseDate;
                  _endDate = DateTime.now();
                }
              }),
            ),
            const SizedBox(height: 16),
            _buildNumberField('Costo Totale (€)', _totalCostCtrl, autofocus: true),
            const SizedBox(height: 16),
            if (catType == 'mensile')
              _buildMonthSelector()
            else if (catType == 'annuale')
              _buildAnnualSelector()
            else if (catType == 'intervallo')
              _buildIntervalSelector()
            else
              _buildDateSelector(),
            const SizedBox(height: 16),
            TextField(
              controller: _notesCtrl,
              decoration: InputDecoration(labelText: 'Note (Opzionale)', border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
            ),
          ],
        );
        break;
      default:
        break;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (widget.recordToEdit == null) ...[
              IconButton(
                icon: const Icon(Icons.arrow_back),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => setState(() {
                  _currentStep = AddStep.menu;
                  _error = null;
                }),
              ),
              const SizedBox(width: 16),
            ],
            Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          ],
        ),
        const SizedBox(height: 24),
        formFields,
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.bold)),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _saveRecord,
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(widget.recordToEdit == null ? 'SALVA' : 'AGGIORNA', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNumberField(String label, TextEditingController controller, {bool autofocus = false}) {
    return TextField(
      controller: controller,
      autofocus: autofocus,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      decoration: InputDecoration(labelText: label, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16))),
    );
  }

  Widget _buildDateSelector() {
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year && _selectedDate.month == now.month && _selectedDate.day == now.day;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Data: ${DateFormat('dd/MM/yyyy').format(_selectedDate)}${isToday ? ' (oggi)' : ''}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      subtitle: const Text('Tocca per cambiarla', style: TextStyle(fontSize: 12, color: Colors.grey)),
      trailing: const Icon(Icons.calendar_today),
      onTap: () async {
        final d = await showDatePicker(context: context, initialDate: _selectedDate, firstDate: DateTime(2020), lastDate: now, locale: const Locale("it", "IT"));
        // Mantiene l'ora originale, così l'ordine dei record nello stesso giorno resta naturale
        if (d != null) setState(() => _selectedDate = DateTime(d.year, d.month, d.day, _selectedDate.hour, _selectedDate.minute, _selectedDate.second));
      },
    );
  }

  Widget _buildMonthSelector() {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Competenza Mese: ${DateFormat('MMMM yyyy', 'it_IT').format(_selectedDate)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
      trailing: const Icon(Icons.calendar_month),
      onTap: () async {
        final d = await showDatePicker(
          context: context,
          initialDate: _selectedDate,
          firstDate: DateTime(2020),
          lastDate: DateTime.now(),
          locale: const Locale("it", "IT"),
          initialDatePickerMode: DatePickerMode.year,
        );
        if (d != null) setState(() => _selectedDate = DateTime(d.year, d.month, 1));
      },
    );
  }

  Widget _buildAnnualSelector() {
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Inizio Validità: ${DateFormat('dd/MM/yyyy').format(_startDate)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          subtitle: Text('Fine (auto): ${DateFormat('dd/MM/yyyy').format(_endDate)}', style: const TextStyle(fontSize: 14, color: Colors.grey)),
          trailing: const Icon(Icons.calendar_today),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _startDate, firstDate: DateTime(2020), lastDate: DateTime(2030), locale: const Locale("it", "IT"));
            if (d != null) {
              setState(() {
                _startDate = d;
                _endDate = DateTime(d.year + 1, d.month, d.day - 1);
              });
            }
          },
        ),
      ],
    );
  }

  Widget _buildIntervalSelector() {
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Data Acquisto/Prec.: ${DateFormat('dd/MM/yyyy').format(_startDate)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.history),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _startDate, firstDate: DateTime(2020), lastDate: DateTime.now(), locale: const Locale("it", "IT"));
            if (d != null) setState(() => _startDate = d);
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Data Tagliando: ${DateFormat('dd/MM/yyyy').format(_endDate)}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          trailing: const Icon(Icons.build),
          onTap: () async {
            final d = await showDatePicker(context: context, initialDate: _endDate, firstDate: DateTime(2020), lastDate: DateTime.now(), locale: const Locale("it", "IT"));
            if (d != null) setState(() => _endDate = d);
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom + 16, top: 24, left: 24, right: 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 50, height: 5, decoration: BoxDecoration(color: Theme.of(context).colorScheme.outlineVariant, borderRadius: BorderRadius.circular(10))),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(begin: const Offset(0.05, 0), end: Offset.zero).animate(animation),
                    child: child,
                  ),
                );
              },
              child: _currentStep == AddStep.menu ? _buildMenu() : _buildForm(),
            ),
          ],
        ),
      ),
    );
  }
}