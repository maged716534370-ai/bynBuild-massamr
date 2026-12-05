import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';
import '../widgets/asm_widgets.dart';

class AccountingScreen extends StatefulWidget {
  final AsmController ctrl;
  const AccountingScreen({super.key, required this.ctrl});

  @override
  State<AccountingScreen> createState() => _AccountingScreenState();
}

class _AccountingScreenState extends State<AccountingScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<AccountModel> _accounts = [];
  List<Map<String, Object?>> _journals = [];
  List<Map<String, Object?>> _periods = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final accs = (await d.query('accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'code ASC'))
        .map(AccountModel.fromMap)
        .toList();
    final jes = await d.query('journal_entries', where: 'company_id = ? AND is_deleted = 0', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC', limit: 100);
    final pds = await d.query('accounting_periods', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId]);
    if (mounted) {
      setState(() {
        _accounts = accs;
        _journals = jes;
        _periods = pds;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _addAccountDialog() async {
    final codeCtrl = TextEditingController();
    final nameArCtrl = TextEditingController();
    final nameEnCtrl = TextEditingController();
    String type = 'asset';

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('إضافة حساب في الشجرة', 'Add Account')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: codeCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('رقم الحساب', 'Account Code'))),
              const SizedBox(height: 8),
              TextField(controller: nameArCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الاسم بالعربية', 'Arabic Name'))),
              const SizedBox(height: 8),
              TextField(controller: nameEnCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الاسم بالإنجليزية', 'English Name'))),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: type,
                items: const [
                  DropdownMenuItem(value: 'asset', child: Text('أصل / Asset')),
                  DropdownMenuItem(value: 'liability', child: Text('خصم / Liability')),
                  DropdownMenuItem(value: 'equity', child: Text('ملكية / Equity')),
                  DropdownMenuItem(value: 'revenue', child: Text('إيراد / Revenue')),
                  DropdownMenuItem(value: 'expense', child: Text('مصروف / Expense')),
                ],
                onChanged: (v) => setD(() => type = v ?? 'asset'),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                if (codeCtrl.text.trim().isEmpty || nameArCtrl.text.trim().isEmpty) return;
                final d = await AsmDatabase.instance.db;
                await d.insert('accounts', {
                  'company_id': widget.ctrl.activeCompanyId,
                  'code': codeCtrl.text.trim(),
                  'name_ar': nameArCtrl.text.trim(),
                  'name_en': nameEnCtrl.text.trim().isEmpty ? nameArCtrl.text.trim() : nameEnCtrl.text.trim(),
                  'type': type,
                  'currency': widget.ctrl.activeCurrency,
                  'balance': 0,
                  'is_system': 0,
                });
                Navigator.pop(ctx, true);
              },
              child: Text(widget.ctrl.s.save),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    nameArCtrl.dispose();
    nameEnCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _manualJournalDialog() async {
    if (_accounts.length < 2) return;
    AccountModel debitAcc = _accounts.first;
    AccountModel creditAcc = _accounts[1];
    final amtCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('قيد يومي يدوي مزدوج', 'Manual Double-Entry Journal')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: debitAcc.id,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('الحساب المدين (من حـ/)', 'Debit Account')),
                items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.code} - ${a.nameAr}'))).toList(),
                onChanged: (v) => setD(() => debitAcc = _accounts.firstWhere((e) => e.id == v)),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: creditAcc.id,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('الحساب الدائن (إلى حـ/)', 'Credit Account')),
                items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.code} - ${a.nameAr}'))).toList(),
                onChanged: (v) => setD(() => creditAcc = _accounts.firstWhere((e) => e.id == v)),
              ),
              const SizedBox(height: 8),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('المبلغ', 'Amount'))),
              const SizedBox(height: 8),
              TextField(controller: descCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('البيان / الوصف', 'Description'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                final amt = double.tryParse(amtCtrl.text.trim()) ?? 0;
                if (amt <= 0) return;
                try {
                  await AsmDatabase.instance.postManualJournal(
                    companyId: widget.ctrl.activeCompanyId,
                    branchId: widget.ctrl.activeBranchId,
                    description: descCtrl.text.trim().isEmpty ? 'قيد يدوي' : descCtrl.text.trim(),
                    currency: widget.ctrl.activeCurrency,
                    userName: widget.ctrl.activeUser?.name ?? 'Accountant',
                    lines: [
                      (accountId: debitAcc.id, code: debitAcc.code, name: debitAcc.nameAr, debit: amt, credit: 0),
                      (accountId: creditAcc.id, code: creditAcc.code, name: creditAcc.nameAr, debit: 0, credit: amt),
                    ],
                  );
                  Navigator.pop(ctx, true);
                } catch (e) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
                }
              },
              child: Text(widget.ctrl.s.confirm),
            ),
          ],
        ),
      ),
    );
    amtCtrl.dispose();
    descCtrl.dispose();
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabs: [
            Tab(text: s.t('شجرة الحسابات', 'Chart of Accounts')),
            Tab(text: s.t('دفتر اليومية (${_journals.length})', 'Journal Entries')),
            Tab(text: s.t('ميزان المراجعة والدخل', 'Trial Balance & P&L')),
            Tab(text: s.t('الفترات المالية', 'Fiscal Periods')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _addAccountDialog, icon: const Icon(Icons.add), label: Text(s.t('حساب جديد', 'New Account'))),
                  ),
                  const SizedBox(height: 10),
                  ..._accounts.map((a) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          dense: true,
                          leading: Chip(label: Text(a.code)),
                          title: Text(widget.ctrl.isAr ? a.nameAr : a.nameEn, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(a.type),
                          trailing: Text(AsmFormatters.money(a.balance, currency: a.currency, hide: widget.ctrl.hideBalances),
                              style: const TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _manualJournalDialog, icon: const Icon(Icons.edit_note), label: Text(s.t('قيد يومي يدوي', 'New Journal Entry'))),
                  ),
                  const SizedBox(height: 10),
                  if (_journals.isEmpty)
                    Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData)))
                  else
                    ..._journals.map((j) => Card(
                          margin: const EdgeInsets.only(bottom: 6),
                          child: ListTile(
                            title: Text('${j['entry_no']} — ${j['description']}'),
                            subtitle: Text('${j['entry_date']} • ${j['created_by']}'),
                            trailing: Text(AsmFormatters.money((j['total_debit'] as num).toDouble(), currency: '${j['currency']}')),
                          ),
                        )),
                ],
              ),
              _buildTrialBalanceTab(context),
              ListView(
                padding: const EdgeInsets.all(12),
                children: _periods.map((p) {
                  final closed = ((p['is_closed'] as num?) ?? 0) == 1;
                  return Card(
                    child: ListTile(
                      title: Text('${p['period_name']}'),
                      subtitle: Text('${p['start_date']} -> ${p['end_date']}'),
                      trailing: FilledButton(
                        onPressed: () async {
                          if (!(widget.ctrl.activeUser?.canClosePeriod ?? true)) return;
                          final d = await AsmDatabase.instance.db;
                          await d.update(
                            'accounting_periods',
                            {'is_closed': closed ? 0 : 1, 'closed_at': closed ? '' : AsmFormatters.isoNow()},
                            where: 'id = ?',
                            whereArgs: [p['id']],
                          );
                          _load();
                        },
                        child: Text(closed ? s.t('إعادة فتح', 'Reopen') : s.t('إقفال الفترة', 'Close Period')),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTrialBalanceTab(BuildContext context) {
    final s = widget.ctrl.s;
    double totalRev = 0, totalExp = 0, totalAssets = 0, totalLiab = 0;
    for (final a in _accounts) {
      if (a.type == 'revenue') totalRev += -a.balance;
      if (a.type == 'expense') totalExp += a.balance;
      if (a.type == 'asset') totalAssets += a.balance;
      if (a.type == 'liability') totalLiab += -a.balance;
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('قائمة الدخل المختصرة', 'Income Statement'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const Divider(),
                ListTile(dense: true, title: Text(s.t('إجمالي الإيرادات', 'Total Revenue')), trailing: Text(AsmFormatters.money(totalRev, currency: widget.ctrl.activeCurrency))),
                ListTile(dense: true, title: Text(s.t('إجمالي التكلفة والمصروفات', 'COGS & Expenses')), trailing: Text(AsmFormatters.money(totalExp, currency: widget.ctrl.activeCurrency))),
                ListTile(dense: true, title: Text(s.t('صافي الربح / الخسارة', 'Net Income'), style: const TextStyle(fontWeight: FontWeight.bold)), trailing: Text(AsmFormatters.money(totalRev - totalExp, currency: widget.ctrl.activeCurrency), style: const TextStyle(fontWeight: FontWeight.bold))),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('ملخص الميزانية العمومية', 'Balance Sheet Summary'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const Divider(),
                ListTile(dense: true, title: Text(s.t('إجمالي الأصول', 'Total Assets')), trailing: Text(AsmFormatters.money(totalAssets, currency: widget.ctrl.activeCurrency))),
                ListTile(dense: true, title: Text(s.t('إجمالي الخصوم', 'Total Liabilities')), trailing: Text(AsmFormatters.money(totalLiab, currency: widget.ctrl.activeCurrency))),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CashBanksScreen extends StatefulWidget {
  final AsmController ctrl;
  const CashBanksScreen({super.key, required this.ctrl});

  @override
  State<CashBanksScreen> createState() => _CashBanksScreenState();
}

class _CashBanksScreenState extends State<CashBanksScreen> {
  List<CashAccountModel> _accounts = [];
  List<Map<String, Object?>> _vouchers = [];
  List<Map<String, Object?>> _shifts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final accs = (await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId])).map(CashAccountModel.fromMap).toList();
    final vchs = await d.query('vouchers', where: 'company_id = ? AND is_deleted = 0', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC', limit: 60);
    final shs = await d.query('cash_shifts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC', limit: 20);
    if (mounted) {
      setState(() {
        _accounts = accs;
        _vouchers = vchs;
        _shifts = shs;
      });
    }
  }

  Future<void> _transferDialog() async {
    if (_accounts.length < 2) return;
    int fromId = _accounts.first.id;
    int toId = _accounts[1].id;
    final amtCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('تحويل بين الصناديق والبنوك', 'Internal Cash/Bank Transfer')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: fromId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('من', 'From')),
                items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${AsmFormatters.number(a.balance)})'))).toList(),
                onChanged: (v) => setD(() => fromId = v ?? fromId),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: toId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('إلى', 'To')),
                items: _accounts.map((a) => DropdownMenuItem(value: a.id, child: Text('${a.name} (${AsmFormatters.number(a.balance)})'))).toList(),
                onChanged: (v) => setD(() => toId = v ?? toId),
              ),
              const SizedBox(height: 8),
              TextField(controller: amtCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('المبلغ', 'Amount'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                try {
                  await AsmDatabase.instance.postVoucher(
                    companyId: widget.ctrl.activeCompanyId,
                    branchId: widget.ctrl.activeBranchId,
                    type: 'transfer',
                    cashAccountId: fromId,
                    targetCashAccountId: toId,
                    currency: widget.ctrl.activeCurrency,
                    exchangeRate: 1,
                    amount: double.tryParse(amtCtrl.text.trim()) ?? 0,
                    userName: widget.ctrl.activeUser?.name ?? 'User',
                  );
                  Navigator.pop(ctx, true);
                } catch (e) {
                  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
                }
              },
              child: Text(widget.ctrl.s.confirm),
            ),
          ],
        ),
      ),
    );
    amtCtrl.dispose();
    if (ok == true) {
      await widget.ctrl.reloadAll();
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => AsmQuickVoucherDialog(ctrl: widget.ctrl, initialType: 'receipt'));
                if (ok == true) _load();
              },
              icon: const Icon(Icons.south_west),
              label: Text(s.t('سند قبض', 'Receipt')),
            ),
            FilledButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => AsmQuickVoucherDialog(ctrl: widget.ctrl, initialType: 'payment'));
                if (ok == true) _load();
              },
              icon: const Icon(Icons.north_east),
              label: Text(s.t('سند صرف', 'Payment')),
            ),
            OutlinedButton.icon(onPressed: _transferDialog, icon: const Icon(Icons.swap_horiz), label: Text(s.t('تحويل داخلي', 'Transfer'))),
            OutlinedButton.icon(
              onPressed: () async {
                if (_accounts.isEmpty) return;
                final d = await AsmDatabase.instance.db;
                final openShift = asmFirstOrNull(_shifts, (sh) => sh['status'] == 'open');
                if (openShift == null) {
                  await d.insert('cash_shifts', {
                    'company_id': widget.ctrl.activeCompanyId,
                    'branch_id': widget.ctrl.activeBranchId,
                    'cash_account_id': _accounts.first.id,
                    'cashier_name': widget.ctrl.activeUser?.name ?? 'Cashier',
                    'opening_amount': _accounts.first.balance,
                    'expected_amount': _accounts.first.balance,
                    'status': 'open',
                    'opened_at': AsmFormatters.isoNow(),
                  });
                } else {
                  await d.update(
                    'cash_shifts',
                    {
                      'counted_amount': _accounts.first.balance,
                      'expected_amount': _accounts.first.balance,
                      'variance': 0,
                      'status': 'closed',
                      'closed_at': AsmFormatters.isoNow(),
                    },
                    where: 'id = ?',
                    whereArgs: [openShift['id']],
                  );
                }
                _load();
              },
              icon: const Icon(Icons.point_of_sale),
              label: Text(_shifts.any((sh) => sh['status'] == 'open') ? s.t('إغلاق وردية الكاشير', 'Close Shift') : s.t('فتح وردية الكاشير', 'Open Shift')),
            ),
          ],
        ),
        const SizedBox(height: 16),
        ..._accounts.map((a) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(a.accountType == 'bank' ? Icons.account_balance : Icons.savings),
                title: Text(a.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(a.accountType == 'bank' ? a.bankName : s.t('صندوق نقدي', 'Cashbox')),
                trailing: Text(AsmFormatters.money(a.balance, currency: a.currency, hide: widget.ctrl.hideBalances),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ),
            )),
        const SizedBox(height: 16),
        Text(s.t('حركة السندات الأخيرة', 'Recent Vouchers'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_vouchers.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(s.noData))))
        else
          ..._vouchers.map((v) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  dense: true,
                  title: Text('${v['voucher_no']} (${v['type']}) ${v['party_name'] ?? ''}'),
                  subtitle: Text('${v['category'] ?? ''} • ${'${v['created_at']}'.substring(0, 16)}'),
                  trailing: Text(AsmFormatters.money((v['amount'] as num).toDouble(), currency: '${v['currency']}', hide: widget.ctrl.hideBalances)),
                ),
              )),
      ],
    );
  }
}

class CurrenciesExpensesScreen extends StatefulWidget {
  final AsmController ctrl;
  const CurrenciesExpensesScreen({super.key, required this.ctrl});

  @override
  State<CurrenciesExpensesScreen> createState() => _CurrenciesExpensesScreenState();
}

class _CurrenciesExpensesScreenState extends State<CurrenciesExpensesScreen> {
  List<Map<String, Object?>> _expenses = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final exp = await d.query(
      'vouchers',
      where: "company_id = ? AND is_deleted = 0 AND type = 'expense'",
      whereArgs: [widget.ctrl.activeCompanyId],
      orderBy: 'id DESC',
    );
    if (mounted) setState(() => _expenses = exp);
  }

  Future<void> _editRateDialog(CurrencyModel c) async {
    final buyCtrl = TextEditingController(text: c.buyRate.toString());
    final sellCtrl = TextEditingController(text: c.sellRate.toString());
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('${widget.ctrl.s.t('تحديث سعر صرف', 'Update Rate')}: ${c.code}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: buyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر الشراء', 'Buy Rate'))),
            const SizedBox(height: 8),
            TextField(controller: sellCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر البيع', 'Sell Rate'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              final b = double.tryParse(buyCtrl.text.trim()) ?? c.buyRate;
              final s = double.tryParse(sellCtrl.text.trim()) ?? c.sellRate;
              final avg = (b + s) / 2;
              final d = await AsmDatabase.instance.db;
              await d.update('currencies', {'buy_rate': b, 'sell_rate': s, 'avg_rate': avg}, where: 'code = ?', whereArgs: [c.code]);
              await d.insert('currency_rates_history', {
                'currency_code': c.code,
                'buy_rate': b,
                'sell_rate': s,
                'avg_rate': avg,
                'changed_by': widget.ctrl.activeUser?.name ?? 'User',
                'created_at': AsmFormatters.isoNow(),
              });
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    buyCtrl.dispose();
    sellCtrl.dispose();
    if (ok == true) widget.ctrl.reloadAll();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.t('العملات وأسعار الصرف', 'Currencies & Exchange Rates'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          ],
        ),
        const SizedBox(height: 8),
        ...widget.ctrl.currencies.map((c) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                leading: CircleAvatar(child: Text(c.symbol)),
                title: Text('${c.code} — ${widget.ctrl.isAr ? c.nameAr : c.nameEn}'),
                subtitle: Text('${s.t('شراء', 'Buy')}: ${c.buyRate} | ${s.t('بيع', 'Sell')}: ${c.sellRate} | ${s.t('متوسط', 'Avg')}: ${c.avgRate}'),
                trailing: c.isBase
                    ? Chip(label: Text(s.t('أساسية', 'Base')))
                    : IconButton(icon: const Icon(Icons.edit), onPressed: () => _editRateDialog(c)),
              ),
            )),
        const SizedBox(height: 18),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(s.t('سجل المصروفات (${_expenses.length})', 'Expenses Log'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
            FilledButton.icon(
              onPressed: () async {
                final ok = await showDialog<bool>(context: context, builder: (_) => AsmQuickVoucherDialog(ctrl: widget.ctrl, initialType: 'expense'));
                if (ok == true) _load();
              },
              icon: const Icon(Icons.add),
              label: Text(s.t('تسجيل مصروف', 'Add Expense')),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_expenses.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(s.noData))))
        else
          ..._expenses.map((e) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text('${e['category']} (${e['voucher_no']})'),
                  subtitle: Text('${e['notes'] ?? ''} • ${'${e['created_at']}'.substring(0, 10)}'),
                  trailing: Text(AsmFormatters.money((e['amount'] as num).toDouble(), currency: '${e['currency']}', hide: widget.ctrl.hideBalances),
                      style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                ),
              )),
      ],
    );
  }
}
