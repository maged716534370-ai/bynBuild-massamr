import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';

class InventoryScreen extends StatefulWidget {
  final AsmController ctrl;
  const InventoryScreen({super.key, required this.ctrl});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  List<ProductModel> _products = [];
  List<WarehouseModel> _warehouses = [];
  List<Map<String, Object?>> _movements = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final prods = await AsmDatabase.instance.getProducts(widget.ctrl.activeCompanyId, query: _searchCtrl.text.trim());
    final wh = (await d.query('warehouses', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId])).map(WarehouseModel.fromMap).toList();
    final movs = await d.rawQuery('''
      SELECT sm.*, p.name AS product_name, w.name AS warehouse_name
      FROM stock_movements sm
      JOIN products p ON p.id = sm.product_id
      JOIN warehouses w ON w.id = sm.warehouse_id
      WHERE sm.company_id = ?
      ORDER BY sm.id DESC LIMIT 80
    ''', [widget.ctrl.activeCompanyId]);

    if (mounted) {
      setState(() {
        _products = prods;
        _warehouses = wh;
        _movements = movs;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addOrEditProduct([ProductModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final skuCtrl = TextEditingController(text: existing?.sku ?? 'SKU-${DateTime.now().millisecondsSinceEpoch % 100000}');
    final barcodeCtrl = TextEditingController(text: existing?.barcode ?? '');
    final catCtrl = TextEditingController(text: existing?.category ?? 'عام');
    final unitCtrl = TextEditingController(text: existing?.unit ?? 'حبة');
    final costCtrl = TextEditingController(text: (existing?.costPrice ?? 0).toString());
    final priceCtrl = TextEditingController(text: (existing?.salePrice ?? 0).toString());
    final wholesaleCtrl = TextEditingController(text: (existing?.wholesalePrice ?? 0).toString());
    final minCtrl = TextEditingController(text: (existing?.minStock ?? 5).toString());
    final initQtyCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(existing == null ? widget.ctrl.s.t('إضافة منتج جديد', 'Add Product') : widget.ctrl.s.t('تعديل المنتج', 'Edit Product')),
        content: SingleChildScrollView(
          child: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم المنتج *', 'Product Name *'))),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: skuCtrl, decoration: const InputDecoration(labelText: 'SKU'))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: barcodeCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الباركود', 'Barcode')))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: catCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('التصنيف', 'Category')))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: unitCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الوحدة', 'Unit')))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر الشراء', 'Cost')))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: priceCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر البيع', 'Sale Price')))),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: wholesaleCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('سعر الجملة', 'Wholesale')))),
                    const SizedBox(width: 8),
                    Expanded(child: TextField(controller: minCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الحد الأدنى', 'Min Stock')))),
                  ],
                ),
                if (existing == null) ...[
                  const SizedBox(height: 8),
                  TextField(controller: initQtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الرصيد الافتتاحي في المستودع الرئيسي', 'Opening Stock'))),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final d = await AsmDatabase.instance.db;
              final data = {
                'company_id': widget.ctrl.activeCompanyId,
                'sku': skuCtrl.text.trim(),
                'barcode': barcodeCtrl.text.trim(),
                'name': name,
                'category': catCtrl.text.trim(),
                'unit': unitCtrl.text.trim(),
                'cost_price': double.tryParse(costCtrl.text.trim()) ?? 0,
                'sale_price': double.tryParse(priceCtrl.text.trim()) ?? 0,
                'wholesale_price': double.tryParse(wholesaleCtrl.text.trim()) ?? 0,
                'min_stock': double.tryParse(minCtrl.text.trim()) ?? 5,
                'tax_rate': widget.ctrl.defaultTaxRate,
              };
              if (existing == null) {
                data['created_at'] = AsmFormatters.isoNow();
                final pid = await d.insert('products', data);
                final initQty = double.tryParse(initQtyCtrl.text.trim()) ?? 0;
                if (initQty > 0 && _warehouses.isNotEmpty) {
                  await AsmDatabase.instance.adjustStock(
                    companyId: widget.ctrl.activeCompanyId,
                    branchId: widget.ctrl.activeBranchId,
                    warehouseId: _warehouses.first.id,
                    productId: pid,
                    countedQty: initQty,
                    userName: widget.ctrl.activeUser?.name ?? 'User',
                    notes: 'رصيد افتتاحي',
                  );
                }
              } else {
                await d.update('products', data, where: 'id = ?', whereArgs: [existing.id]);
              }
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    skuCtrl.dispose();
    barcodeCtrl.dispose();
    catCtrl.dispose();
    unitCtrl.dispose();
    costCtrl.dispose();
    priceCtrl.dispose();
    wholesaleCtrl.dispose();
    minCtrl.dispose();
    initQtyCtrl.dispose();

    if (ok == true) {
      await widget.ctrl.reloadAll();
      _load();
    }
  }

  Future<void> _stockCountDialog(ProductModel p) async {
    if (_warehouses.isEmpty) return;
    int whId = _warehouses.first.id;
    final qtyCtrl = TextEditingController(text: p.totalStock.toString());
    final notesCtrl = TextEditingController(text: 'جرد وتسوية');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text('${widget.ctrl.s.t('جرد الصنف', 'Stock Count')}: ${p.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: whId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('المستودع', 'Warehouse')),
                items: _warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                onChanged: (v) => setD(() => whId = v ?? whId),
              ),
              const SizedBox(height: 10),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الكمية الفعلية المعدودة', 'Counted Qty'))),
              const SizedBox(height: 10),
              TextField(controller: notesCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('سبب التسوية', 'Reason'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                final counted = double.tryParse(qtyCtrl.text.trim()) ?? 0;
                await AsmDatabase.instance.adjustStock(
                  companyId: widget.ctrl.activeCompanyId,
                  branchId: widget.ctrl.activeBranchId,
                  warehouseId: whId,
                  productId: p.id,
                  countedQty: counted,
                  userName: widget.ctrl.activeUser?.name ?? 'User',
                  notes: notesCtrl.text.trim(),
                );
                Navigator.pop(ctx, true);
              },
              child: Text(widget.ctrl.s.confirm),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
    notesCtrl.dispose();
    if (ok == true) {
      await widget.ctrl.reloadAll();
      _load();
    }
  }

  Future<void> _addWarehouseDialog() async {
    final nameCtrl = TextEditingController();
    final locCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('إضافة مستودع', 'Add Warehouse')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم المستودع', 'Warehouse Name'))),
            const SizedBox(height: 8),
            TextField(controller: locCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الموقع', 'Location'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('warehouses', {
                'company_id': widget.ctrl.activeCompanyId,
                'branch_id': widget.ctrl.activeBranchId,
                'name': nameCtrl.text.trim(),
                'location': locCtrl.text.trim(),
                'is_main': 0,
                'created_at': AsmFormatters.isoNow(),
              });
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    locCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _transferDialog() async {
    if (_warehouses.length < 2 || _products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.ctrl.s.t('يتطلب مستودعين ومنتجاً واحداً على الأقل', 'Requires at least 2 warehouses and 1 product'))));
      return;
    }
    int fromId = _warehouses.first.id;
    int toId = _warehouses[1].id;
    int prodId = _products.first.id;
    final qtyCtrl = TextEditingController(text: '1');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('تحويل مخزون بين المستودعات', 'Warehouse Transfer')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: prodId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('المنتج', 'Product')),
                items: _products.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                onChanged: (v) => setD(() => prodId = v ?? prodId),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: fromId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('من مستودع', 'From')),
                items: _warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                onChanged: (v) => setD(() => fromId = v ?? fromId),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<int>(
                value: toId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('إلى مستودع', 'To')),
                items: _warehouses.map((w) => DropdownMenuItem(value: w.id, child: Text(w.name))).toList(),
                onChanged: (v) => setD(() => toId = v ?? toId),
              ),
              const SizedBox(height: 8),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الكمية', 'Quantity'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                try {
                  await AsmDatabase.instance.transferWarehouseStock(
                    companyId: widget.ctrl.activeCompanyId,
                    branchId: widget.ctrl.activeBranchId,
                    fromWarehouseId: fromId,
                    toWarehouseId: toId,
                    productId: prodId,
                    quantity: double.tryParse(qtyCtrl.text.trim()) ?? 0,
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
    qtyCtrl.dispose();
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditProduct(),
        icon: const Icon(Icons.add),
        label: Text(s.t('منتج جديد', 'Add Product')),
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabCtrl,
            tabs: [
              Tab(text: s.t('الكتالوج (${_products.length})', 'Products')),
              Tab(text: s.t('المستودعات (${_warehouses.length})', 'Warehouses')),
              Tab(text: s.t('حركة المخزون', 'Movements')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (_) => _load(),
                        decoration: InputDecoration(
                          hintText: s.t('بحث بالاسم أو الباركود أو SKU...', 'Search name, barcode, SKU...'),
                          prefixIcon: const Icon(Icons.search),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _products.isEmpty
                          ? Center(child: Text(s.noData))
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                              itemCount: _products.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final p = _products[i];
                                final isLow = p.totalStock <= p.minStock;
                                return Card(
                                  child: ListTile(
                                    title: Row(
                                      children: [
                                        Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                                        if (isLow)
                                          Chip(
                                            label: Text(s.t('قرب النفاد', 'Low'), style: const TextStyle(fontSize: 10, color: Colors.white)),
                                            backgroundColor: Colors.red,
                                          ),
                                      ],
                                    ),
                                    subtitle: Text('${p.sku} • ${s.t('شراء', 'Cost')}: ${AsmFormatters.number(p.costPrice)} | ${s.t('بيع', 'Sale')}: ${AsmFormatters.number(p.salePrice)}'),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text('${AsmFormatters.number(p.totalStock)} ${p.unit}', style: const TextStyle(fontWeight: FontWeight.bold)),
                                        IconButton(tooltip: s.t('جرد', 'Count'), icon: const Icon(Icons.fact_check_outlined), onPressed: () => _stockCountDialog(p)),
                                        IconButton(tooltip: s.edit, icon: const Icon(Icons.edit_outlined), onPressed: () => _addOrEditProduct(p)),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        FilledButton.icon(onPressed: _addWarehouseDialog, icon: const Icon(Icons.add_business), label: Text(s.t('مستودع جديد', 'New Warehouse'))),
                        OutlinedButton.icon(onPressed: _transferDialog, icon: const Icon(Icons.swap_horiz), label: Text(s.t('تحويل مخزون', 'Transfer Stock'))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ..._warehouses.map((w) => Card(
                          margin: const EdgeInsets.only(bottom: 8),
                          child: ListTile(
                            leading: const Icon(Icons.warehouse),
                            title: Text(w.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(w.location),
                            trailing: w.isMain ? Chip(label: Text(s.t('رئيسي', 'Main'))) : null,
                          ),
                        )),
                  ],
                ),
                _movements.isEmpty
                    ? Center(child: Text(s.noData))
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _movements.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, i) {
                          final m = _movements[i];
                          final qty = (m['quantity'] as num).toDouble();
                          return ListTile(
                            dense: true,
                            leading: Icon(qty >= 0 ? Icons.arrow_downward : Icons.arrow_upward, color: qty >= 0 ? Colors.green : Colors.red),
                            title: Text('${m['product_name']} (${m['warehouse_name']})'),
                            subtitle: Text('${m['movement_type']} • ${m['reference_no']} • ${'${m['created_at']}'.substring(0, 16)}'),
                            trailing: Text('${qty > 0 ? '+' : ''}${AsmFormatters.number(qty)}', style: TextStyle(fontWeight: FontWeight.bold, color: qty >= 0 ? Colors.green : Colors.red)),
                          );
                        },
                      ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
