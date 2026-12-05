import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../services/pdf_service.dart';
import '../state/asm_controller.dart';

class PosSalesScreen extends StatefulWidget {
  final AsmController ctrl;
  const PosSalesScreen({super.key, required this.ctrl});

  @override
  State<PosSalesScreen> createState() => _PosSalesScreenState();
}

class _PosSalesScreenState extends State<PosSalesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  final _discountCtrl = TextEditingController(text: '0');
  final _paidCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  List<ProductModel> _products = [];
  List<PartyModel> _customers = [];
  List<WarehouseModel> _warehouses = [];
  List<CashAccountModel> _cashAccounts = [];
  List<InvoiceModel> _invoices = [];
  List<InvoiceModel> _heldInvoices = [];

  final List<InvoiceLineDraft> _cart = [];
  int? _selectedCustomerId;
  int? _selectedWarehouseId;
  int? _selectedCashId;
  String _paymentMode = 'cash'; // cash, credit, mixed
  bool _isReturn = false;
  int _installments = 0;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadAll();
  }

  Future<void> _loadAll() async {
    final d = await AsmDatabase.instance.db;
    final prods = await AsmDatabase.instance.getProducts(widget.ctrl.activeCompanyId, query: _searchCtrl.text.trim());
    final custs = await AsmDatabase.instance.getParties(widget.ctrl.activeCompanyId, 'customer');
    final whRows = await d.query('warehouses', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId]);
    final cashRows = await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId]);
    final invs = await AsmDatabase.instance.getInvoices(widget.ctrl.activeCompanyId, status: 'posted');
    final held = await AsmDatabase.instance.getInvoices(widget.ctrl.activeCompanyId, status: 'held');

    if (mounted) {
      setState(() {
        _products = prods;
        _customers = custs;
        _warehouses = whRows.map(WarehouseModel.fromMap).toList();
        _cashAccounts = cashRows.map(CashAccountModel.fromMap).toList();
        _invoices = invs.where((i) => i.type == 'sale' || i.type == 'sale_return').toList();
        _heldInvoices = held;
        _selectedWarehouseId ??= _warehouses.isNotEmpty ? _warehouses.first.id : null;
        _selectedCashId ??= _cashAccounts.isNotEmpty ? _cashAccounts.first.id : null;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    _discountCtrl.dispose();
    _paidCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  double get _cartSubtotal => _cart.fold(0.0, (a, b) => a + b.lineSubtotal);
  double get _cartTax => _cart.fold(0.0, (a, b) => a + b.taxAmount);
  double get _invoiceDiscount => double.tryParse(_discountCtrl.text.trim()) ?? 0;
  double get _cartTotal => (_cartSubtotal - _invoiceDiscount + _cartTax).clamp(0, double.infinity);

  void _addProductToCart(ProductModel p) {
    final idx = _cart.indexWhere((e) => e.product.id == p.id);
    setState(() {
      if (idx >= 0) {
        _cart[idx].quantity += 1;
      } else {
        _cart.add(InvoiceLineDraft(
          product: p,
          quantity: 1,
          unitPrice: p.salePrice,
          unitLabel: p.unit,
          unitMultiplier: 1,
        ));
      }
      if (_paymentMode == 'cash') {
        _paidCtrl.text = _cartTotal.toStringAsFixed(2);
      }
    });
  }

  void _onBarcodeSubmit(String code) {
    final q = code.trim();
    if (q.isEmpty) return;
    final exact = _products.where((p) => p.barcode == q || p.sku == q);
    if (exact.isNotEmpty) {
      _addProductToCart(exact.first);
      _searchCtrl.clear();
      _loadAll();
    }
  }

  Future<void> _submitInvoice({bool hold = false}) async {
    if (_cart.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.ctrl.s.t('السلة فارغة', 'Cart is empty'))));
      return;
    }
    if (_selectedWarehouseId == null || _selectedCashId == null) return;

    final cust = asmFirstOrNull(_customers, (c) => c.id == _selectedCustomerId);
    final paid = _paymentMode == 'cash'
        ? _cartTotal
        : _paymentMode == 'credit'
            ? 0.0
            : (double.tryParse(_paidCtrl.text.trim()) ?? 0.0);

    setState(() => _saving = true);
    try {
      final invId = await AsmDatabase.instance.postSale(
        companyId: widget.ctrl.activeCompanyId,
        branchId: widget.ctrl.activeBranchId,
        warehouseId: _selectedWarehouseId!,
        partyId: cust?.id,
        partyName: cust?.name ?? widget.ctrl.s.t('عميل نقدي', 'Cash Customer'),
        currency: widget.ctrl.activeCurrency,
        exchangeRate: 1,
        items: _cart,
        invoiceDiscount: _invoiceDiscount,
        paidAmount: paid,
        cashAccountId: _selectedCashId!,
        paymentMethod: _paymentMode,
        userName: widget.ctrl.activeUser?.name ?? 'Cashier',
        preventNegativeStock: widget.ctrl.preventNegativeStock,
        isReturn: _isReturn,
        isHeld: hold,
        installmentMonths: _installments,
        notes: _notesCtrl.text.trim(),
      );

      setState(() {
        _cart.clear();
        _discountCtrl.text = '0';
        _paidCtrl.clear();
        _notesCtrl.clear();
        _installments = 0;
      });
      await widget.ctrl.reloadAll();
      await _loadAll();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(hold
                ? widget.ctrl.s.t('تم تعليق الفاتورة بنجاح', 'Invoice held')
                : widget.ctrl.s.t('تم حفظ الفاتورة وترحيل القيد والمخزون #$invId', 'Invoice posted #$invId')),
            action: hold
                ? null
                : SnackBarAction(
                    label: 'PDF',
                    onPressed: () {
                      final comp = widget.ctrl.activeCompany;
                      if (comp != null) {
                        PdfService.printInvoiceById(invId, comp, widget.ctrl.isAr);
                      }
                    },
                  ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _resumeHeld(InvoiceModel held) async {
    final d = await AsmDatabase.instance.db;
    final itemRows = await d.query('invoice_items', where: 'invoice_id = ?', whereArgs: [held.id]);
    final restored = <InvoiceLineDraft>[];
    for (final r in itemRows) {
      final pid = (r['product_id'] as num).toInt();
      final pMatch = _products.where((e) => e.id == pid);
      if (pMatch.isNotEmpty) {
        restored.add(InvoiceLineDraft(
          product: pMatch.first,
          quantity: (r['quantity'] as num).toDouble(),
          unitPrice: (r['unit_price'] as num).toDouble(),
          discount: (r['discount'] as num).toDouble(),
          unitLabel: r['unit_label'] as String,
          unitMultiplier: (r['unit_multiplier'] as num).toDouble(),
        ));
      }
    }
    await d.delete('invoice_items', where: 'invoice_id = ?', whereArgs: [held.id]);
    await d.delete('invoices', where: 'id = ?', whereArgs: [held.id]);
    setState(() {
      _cart
        ..clear()
        ..addAll(restored);
      _selectedCustomerId = held.partyId;
      _tabCtrl.animateTo(0);
    });
    _loadAll();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          tabs: [
            Tab(icon: const Icon(Icons.point_of_sale), text: s.t('نقطة البيع POS', 'POS Cashier')),
            Tab(icon: const Icon(Icons.receipt_long), text: s.t('الفواتير (${_invoices.length})', 'Invoices (${_invoices.length})')),
            Tab(icon: const Icon(Icons.pause_circle), text: s.t('المعلقة (${_heldInvoices.length})', 'Held (${_heldInvoices.length})')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              _buildPosTab(context),
              _buildInvoicesTab(context),
              _buildHeldTab(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPosTab(BuildContext context) {
    final s = widget.ctrl.s;
    final isWide = MediaQuery.of(context).size.width >= 850;

    final productPanel = Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => _loadAll(),
                  onSubmitted: _onBarcodeSubmit,
                  decoration: InputDecoration(
                    hintText: s.t('ابحث بالاسم أو امسح الباركود / SKU...', 'Search name, Barcode or SKU...'),
                    prefixIcon: const Icon(Icons.qr_code_scanner),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilterChip(
                label: Text(s.t('مرتجع', 'Return')),
                selected: _isReturn,
                onSelected: (v) => setState(() => _isReturn = v),
              ),
            ],
          ),
        ),
        Expanded(
          child: _products.isEmpty
              ? Center(child: Text(s.t('لا توجد منتجات — أضف منتجات من قسم المخزون', 'No products yet — add products in Inventory')))
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: isWide ? 3 : 2,
                    childAspectRatio: 1.4,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                  ),
                  itemCount: _products.length,
                  itemBuilder: (_, i) {
                    final p = _products[i];
                    return Card(
                      child: InkWell(
                        onTap: () => _addProductToCart(p),
                        borderRadius: BorderRadius.circular(14),
                        child: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold)),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(AsmFormatters.money(p.salePrice, currency: widget.ctrl.activeCurrency),
                                      style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 12)),
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text('${AsmFormatters.number(p.totalStock)} ${p.unit}', style: const TextStyle(fontSize: 10)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );

    final cartPanel = Card(
      margin: const EdgeInsets.all(10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    value: _selectedCustomerId,
                    decoration: InputDecoration(labelText: s.t('العميل', 'Customer'), isDense: true),
                    items: [
                      DropdownMenuItem(value: null, child: Text(s.t('عميل نقدي مباشر', 'Cash Walk-in'))),
                      ..._customers.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
                    ],
                    onChanged: (v) => setState(() => _selectedCustomerId = v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _selectedCashId,
                    decoration: InputDecoration(labelText: s.t('الصندوق', 'Cashbox'), isDense: true),
                    items: _cashAccounts.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                    onChanged: (v) => setState(() => _selectedCashId = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _cart.isEmpty
                  ? Center(child: Text(s.t('اضغط على صنف لإضافته للسلة', 'Tap a product to add to cart')))
                  : ListView.separated(
                      itemCount: _cart.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final line = _cart[i];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(line.product.name),
                          subtitle: Text('${AsmFormatters.number(line.unitPrice)} × ${AsmFormatters.number(line.quantity)} ${line.unitLabel}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove_circle_outline, size: 20),
                                onPressed: () => setState(() {
                                  if (line.quantity > 1) {
                                    line.quantity -= 1;
                                  } else {
                                    _cart.removeAt(i);
                                  }
                                }),
                              ),
                              Text(AsmFormatters.number(line.lineTotal), style: const TextStyle(fontWeight: FontWeight.bold)),
                              IconButton(
                                icon: const Icon(Icons.add_circle_outline, size: 20),
                                onPressed: () => setState(() => line.quantity += 1),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _discountCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(labelText: s.t('خصم الفاتورة', 'Discount'), isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SegmentedButton<String>(
                    segments: [
                      ButtonSegment(value: 'cash', label: Text(s.t('نقد', 'Cash'))),
                      ButtonSegment(value: 'credit', label: Text(s.t('آجل', 'Credit'))),
                      ButtonSegment(value: 'mixed', label: Text(s.t('مختلط', 'Split'))),
                    ],
                    selected: {_paymentMode},
                    onSelectionChanged: (v) => setState(() {
                      _paymentMode = v.first;
                      if (_paymentMode == 'cash') _paidCtrl.text = _cartTotal.toStringAsFixed(2);
                      if (_paymentMode == 'credit') _paidCtrl.text = '0';
                    }),
                  ),
                ),
              ],
            ),
            if (_paymentMode != 'cash') ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  if (_paymentMode == 'mixed')
                    Expanded(
                      child: TextField(
                        controller: _paidCtrl,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(labelText: s.t('المدفوع الآن', 'Paid Now'), isDense: true),
                      ),
                    ),
                  if (_paymentMode == 'mixed') const SizedBox(width: 8),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _installments,
                      decoration: InputDecoration(labelText: s.t('جدولة أقساط', 'Installments'), isDense: true),
                      items: [0, 3, 6, 12]
                          .map((m) => DropdownMenuItem(value: m, child: Text(m == 0 ? s.t('دفعة واحدة', 'Single Due') : '$m ${s.t('أشهر', 'months')}')))
                          .toList(),
                      onChanged: (v) => setState(() => _installments = v ?? 0),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(s.t('الإجمالي النهائي:', 'Grand Total:'), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(
                  AsmFormatters.money(_cartTotal, currency: widget.ctrl.activeCurrency),
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 18, color: Theme.of(context).colorScheme.primary),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(
                  onPressed: _saving ? null : () => _submitInvoice(hold: true),
                  icon: const Icon(Icons.pause),
                  label: Text(s.t('تعليق', 'Hold')),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _saving ? null : () => _submitInvoice(hold: false),
                    icon: const Icon(Icons.check_circle),
                    label: Text(_isReturn ? s.t('حفظ المرتجع', 'Post Return') : s.t('اعتماد الفاتورة', 'Post Invoice')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (isWide) {
      return Row(
        children: [
          Expanded(flex: 3, child: productPanel),
          Expanded(flex: 2, child: cartPanel),
        ],
      );
    }

    return Column(
      children: [
        Expanded(flex: 5, child: productPanel),
        Expanded(flex: 6, child: cartPanel),
      ],
    );
  }

  Widget _buildInvoicesTab(BuildContext context) {
    final s = widget.ctrl.s;
    if (_invoices.isEmpty) return Center(child: Text(s.noData));
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: _invoices.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final inv = _invoices[i];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: inv.type == 'sale_return' ? Colors.orange.withOpacity(0.15) : Colors.green.withOpacity(0.15),
              child: Icon(inv.type == 'sale_return' ? Icons.undo : Icons.receipt,
                  color: inv.type == 'sale_return' ? Colors.orange : Colors.green),
            ),
            title: Text('${inv.invoiceNo} — ${inv.partyName}'),
            subtitle: Text('${inv.createdAt.substring(0, 16)} | ${s.t('الربح', 'Profit')}: ${AsmFormatters.money(inv.profit, currency: inv.currency, hide: widget.ctrl.hideBalances)}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(AsmFormatters.money(inv.total, currency: inv.currency), style: const TextStyle(fontWeight: FontWeight.bold)),
                    if (inv.remainingAmount > 0)
                      Text('${s.t('متبقي', 'Due')}: ${AsmFormatters.number(inv.remainingAmount)}', style: const TextStyle(color: Colors.red, fontSize: 11)),
                  ],
                ),
                IconButton(
                  tooltip: s.printPdf,
                  icon: const Icon(Icons.picture_as_pdf),
                  onPressed: () {
                    final comp = widget.ctrl.activeCompany;
                    if (comp != null) PdfService.printInvoiceById(inv.id, comp, widget.ctrl.isAr);
                  },
                ),
                if (widget.ctrl.activeUser?.canDelete ?? true)
                  IconButton(
                    tooltip: s.delete,
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    onPressed: () async {
                      await AsmDatabase.instance.softDeleteInvoice(
                        invoiceId: inv.id,
                        userName: widget.ctrl.activeUser?.name ?? 'User',
                      );
                      await widget.ctrl.reloadAll();
                      _loadAll();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeldTab(BuildContext context) {
    final s = widget.ctrl.s;
    if (_heldInvoices.isEmpty) return Center(child: Text(s.noData));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _heldInvoices.length,
      itemBuilder: (_, i) {
        final h = _heldInvoices[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${h.invoiceNo} — ${h.partyName}'),
            subtitle: Text('${s.t('الإجمالي', 'Total')}: ${AsmFormatters.money(h.total, currency: h.currency)}'),
            trailing: FilledButton.icon(
              onPressed: () => _resumeHeld(h),
              icon: const Icon(Icons.play_arrow),
              label: Text(s.t('استرجاع', 'Resume')),
            ),
          ),
        );
      },
    );
  }
}
