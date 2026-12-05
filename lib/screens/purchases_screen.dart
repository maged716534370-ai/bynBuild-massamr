import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';

class PurchasesScreen extends StatefulWidget {
  final AsmController ctrl;
  const PurchasesScreen({super.key, required this.ctrl});

  @override
  State<PurchasesScreen> createState() => _PurchasesScreenState();
}

class _PurchasesScreenState extends State<PurchasesScreen> {
  final _extraCostCtrl = TextEditingController(text: '0');
  final _paidCtrl = TextEditingController(text: '0');
  List<ProductModel> _products = [];
  List<PartyModel> _suppliers = [];
  List<WarehouseModel> _warehouses = [];
  List<CashAccountModel> _cashAccounts = [];
  List<InvoiceModel> _purchases = [];

  final List<InvoiceLineDraft> _lines = [];
  int? _supplierId;
  int? _warehouseId;
  int? _cashId;
  bool _isReturn = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final prods = await AsmDatabase.instance.getProducts(widget.ctrl.activeCompanyId);
    final sups = await AsmDatabase.instance.getParties(widget.ctrl.activeCompanyId, 'supplier');
    final wh = (await d.query('warehouses', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId])).map(WarehouseModel.fromMap).toList();
    final ca = (await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId])).map(CashAccountModel.fromMap).toList();
    final invs = await AsmDatabase.instance.getInvoices(widget.ctrl.activeCompanyId);

    if (mounted) {
      setState(() {
        _products = prods;
        _suppliers = sups;
        _warehouses = wh;
        _cashAccounts = ca;
        _purchases = invs.where((i) => i.type == 'purchase' || i.type == 'purchase_return').toList();
        _supplierId ??= sups.isNotEmpty ? sups.first.id : null;
        _warehouseId ??= wh.isNotEmpty ? wh.first.id : null;
        _cashId ??= ca.isNotEmpty ? ca.first.id : null;
      });
    }
  }

  @override
  void dispose() {
    _extraCostCtrl.dispose();
    _paidCtrl.dispose();
    super.dispose();
  }

  double get _total {
    final sub = _lines.fold(0.0, (a, b) => a + b.lineTotal);
    return sub + (double.tryParse(_extraCostCtrl.text.trim()) ?? 0);
  }

  Future<void> _addItemDialog() async {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.ctrl.s.t('أضف منتجات أولاً من المخزون', 'Add products first in Inventory'))));
      return;
    }
    ProductModel selected = _products.first;
    final qtyCtrl = TextEditingController(text: '1');
    final costCtrl = TextEditingController(text: selected.costPrice.toString());

    final added = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('إضافة صنف لفاتورة الشراء', 'Add Purchase Item')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: selected.id,
                items: _products.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                onChanged: (v) {
                  final f = _products.firstWhere((p) => p.id == v);
                  setD(() {
                    selected = f;
                    costCtrl.text = f.costPrice.toString();
                  });
                },
              ),
              const SizedBox(height: 10),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الكمية', 'Quantity'))),
              const SizedBox(height: 10),
              TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر التكلفة للوحدة', 'Unit Cost'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () {
                final q = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                final c = double.tryParse(costCtrl.text.trim()) ?? 0;
                if (q > 0) {
                  setState(() {
                    _lines.add(InvoiceLineDraft(
                      product: selected,
                      quantity: q,
                      unitPrice: c,
                      unitLabel: selected.unit,
                    ));
                  });
                }
                Navigator.pop(ctx, true);
              },
              child: Text(widget.ctrl.s.add),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
    costCtrl.dispose();
    if (added == true) setState(() {});
  }

  Future<void> _submit() async {
    if (_lines.isEmpty || _warehouseId == null || _cashId == null) return;
    final sup = asmFirstOrNull(_suppliers, (e) => e.id == _supplierId);
    setState(() => _saving = true);
    try {
      await AsmDatabase.instance.postPurchase(
        companyId: widget.ctrl.activeCompanyId,
        branchId: widget.ctrl.activeBranchId,
        warehouseId: _warehouseId!,
        partyId: sup?.id,
        partyName: sup?.name ?? widget.ctrl.s.t('مورد نقدي', 'Cash Supplier'),
        currency: widget.ctrl.activeCurrency,
        exchangeRate: 1,
        items: _lines,
        extraCost: double.tryParse(_extraCostCtrl.text.trim()) ?? 0,
        paidAmount: double.tryParse(_paidCtrl.text.trim()) ?? 0,
        cashAccountId: _cashId!,
        userName: widget.ctrl.activeUser?.name ?? 'User',
        isReturn: _isReturn,
      );
      setState(() {
        _lines.clear();
        _extraCostCtrl.text = '0';
        _paidCtrl.text = '0';
      });
      await widget.ctrl.reloadAll();
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.ctrl.s.t('تم ترحيل فاتورة الشراء وتحديث متوسط التكلفة والمخزون', 'Purchase posted & cost updated'))));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(s.t('فاتورة مشتريات وتوزيع التكاليف', 'Purchase Invoice & Landing Cost'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold))),
                    FilterChip(label: Text(s.t('مرتجع شراء', 'Purchase Return')), selected: _isReturn, onSelected: (v) => setState(() => _isReturn = v)),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<int?>(
                        value: _supplierId,
                        decoration: InputDecoration(labelText: s.t('المورد', 'Supplier')),
                        items: [
                          DropdownMenuItem(value: null, child: Text(s.t('مورد نقدي', 'Cash Supplier'))),
                          ..._suppliers.map((e) => DropdownMenuItem(value: e.id, child: Text(e.name))),
                        ],
                        onChanged: (v) => setState(() => _supplierId = v),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<int>(
                        value: _warehouseId,
                        decoration: InputDecoration(labelText: s.t('المستودع', 'Warehouse')),
                        items: _warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                        onChanged: (v) => setState(() => _warehouseId = v),
                      ),
                    ),
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<int>(
                        value: _cashId,
                        decoration: InputDecoration(labelText: s.t('الصندوق / البنك', 'Cash / Bank')),
                        items: _cashAccounts.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                        onChanged: (v) => setState(() => _cashId = v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(onPressed: _addItemDialog, icon: const Icon(Icons.add), label: Text(s.t('إضافة صنف', 'Add Item'))),
                if (_lines.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ..._lines.asMap().entries.map((entry) {
                    final i = entry.key;
                    final l = entry.value;
                    return ListTile(
                      dense: true,
                      title: Text(l.product.name),
                      subtitle: Text('${l.quantity} × ${AsmFormatters.number(l.unitPrice)}'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(AsmFormatters.number(l.lineTotal)),
                          IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: () => setState(() => _lines.removeAt(i))),
                        ],
                      ),
                    );
                  }),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _extraCostCtrl,
                        keyboardType: TextInputType.number,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(labelText: s.t('مصاريف شحن/تخليص (توزع على الأصناف)', 'Shipping & Extra Cost')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _paidCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.t('المدفوع للمورد', 'Paid Amount')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${s.t('الإجمالي', 'Total')}: ${AsmFormatters.money(_total, currency: widget.ctrl.activeCurrency)}',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    FilledButton.icon(
                      onPressed: _saving ? null : _submit,
                      icon: const Icon(Icons.save),
                      label: Text(s.t('اعتماد المشتريات', 'Post Purchase')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(s.t('سجل فواتير المشتريات', 'Purchase History'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_purchases.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(s.noData))))
        else
          ..._purchases.map((p) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  title: Text('${p.invoiceNo} — ${p.partyName}'),
                  subtitle: Text('${p.createdAt.substring(0, 10)} | ${s.t('متبقي', 'Due')}: ${AsmFormatters.number(p.remainingAmount)}'),
                  trailing: Text(AsmFormatters.money(p.total, currency: p.currency), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
              )),
      ],
    );
  }
}
