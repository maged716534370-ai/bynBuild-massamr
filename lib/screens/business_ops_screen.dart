import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';

class BusinessOpsScreen extends StatefulWidget {
  final AsmController ctrl;
  const BusinessOpsScreen({super.key, required this.ctrl});

  @override
  State<BusinessOpsScreen> createState() => _BusinessOpsScreenState();
}

class _BusinessOpsScreenState extends State<BusinessOpsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<Map<String, Object?>> _employees = [];
  List<Map<String, Object?>> _assets = [];
  List<Map<String, Object?>> _projects = [];
  List<Map<String, Object?>> _tickets = [];
  List<CashAccountModel> _cashAccounts = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final cid = widget.ctrl.activeCompanyId;
    final emps = await d.query('employees', where: 'company_id = ? AND is_active = 1', whereArgs: [cid], orderBy: 'id DESC');
    final asts = await d.query('fixed_assets', where: 'company_id = ?', whereArgs: [cid], orderBy: 'id DESC');
    final projs = await d.query('projects', where: 'company_id = ?', whereArgs: [cid], orderBy: 'id DESC');
    final tks = await d.query('service_tickets', where: 'company_id = ?', whereArgs: [cid], orderBy: 'id DESC');
    final cas = (await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [cid])).map(CashAccountModel.fromMap).toList();
    if (mounted) {
      setState(() {
        _employees = emps;
        _assets = asts;
        _projects = projs;
        _tickets = tks;
        _cashAccounts = cas;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _addEmployeeDialog() async {
    final nameCtrl = TextEditingController();
    final jobCtrl = TextEditingController();
    final salCtrl = TextEditingController();
    final allowCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('إضافة موظف', 'Add Employee')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الاسم *', 'Name *'))),
            const SizedBox(height: 8),
            TextField(controller: jobCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الوظيفة', 'Job Title'))),
            const SizedBox(height: 8),
            TextField(controller: salCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الراتب الأساسي', 'Base Salary'))),
            const SizedBox(height: 8),
            TextField(controller: allowCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('البدلات', 'Allowances'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('employees', {
                'company_id': widget.ctrl.activeCompanyId,
                'branch_id': widget.ctrl.activeBranchId,
                'emp_code': 'EMP-${DateTime.now().millisecondsSinceEpoch % 10000}',
                'name': nameCtrl.text.trim(),
                'job_title': jobCtrl.text.trim().isEmpty ? 'موظف' : jobCtrl.text.trim(),
                'base_salary': double.tryParse(salCtrl.text.trim()) ?? 0,
                'allowances': double.tryParse(allowCtrl.text.trim()) ?? 0,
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
    jobCtrl.dispose();
    salCtrl.dispose();
    allowCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _addAssetDialog() async {
    final nameCtrl = TextEditingController();
    final costCtrl = TextEditingController();
    final lifeCtrl = TextEditingController(text: '5');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('تسجيل أصل ثابت', 'Add Fixed Asset')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم الأصل', 'Asset Name'))),
            const SizedBox(height: 8),
            TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('التكلفة', 'Cost'))),
            const SizedBox(height: 8),
            TextField(controller: lifeCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('العمر الإنتاجي (سنوات)', 'Useful Life (Years)'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('fixed_assets', {
                'company_id': widget.ctrl.activeCompanyId,
                'branch_id': widget.ctrl.activeBranchId,
                'asset_code': 'AST-${DateTime.now().millisecondsSinceEpoch % 10000}',
                'name': nameCtrl.text.trim(),
                'purchase_date': AsmFormatters.date(DateTime.now()),
                'cost': double.tryParse(costCtrl.text.trim()) ?? 0,
                'useful_life_years': int.tryParse(lifeCtrl.text.trim()) ?? 5,
              });
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    costCtrl.dispose();
    lifeCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _addProjectDialog() async {
    final nameCtrl = TextEditingController();
    final clientCtrl = TextEditingController();
    final budgetCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('إنشاء مشروع', 'New Project')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم المشروع', 'Project Name'))),
            const SizedBox(height: 8),
            TextField(controller: clientCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('العميل', 'Client'))),
            const SizedBox(height: 8),
            TextField(controller: budgetCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الميزانية', 'Budget'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('projects', {
                'company_id': widget.ctrl.activeCompanyId,
                'branch_id': widget.ctrl.activeBranchId,
                'name': nameCtrl.text.trim(),
                'client_name': clientCtrl.text.trim(),
                'budget': double.tryParse(budgetCtrl.text.trim()) ?? 0,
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
    clientCtrl.dispose();
    budgetCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _addTicketDialog() async {
    final custCtrl = TextEditingController();
    final devCtrl = TextEditingController();
    final faultCtrl = TextEditingController();
    final costCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('تذكرة خدمة / صيانة', 'Service / Maintenance Ticket')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: custCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('العميل', 'Customer'))),
            const SizedBox(height: 8),
            TextField(controller: devCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الجهاز', 'Device'))),
            const SizedBox(height: 8),
            TextField(controller: faultCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('العطل', 'Fault'))),
            const SizedBox(height: 8),
            TextField(controller: costCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('التكلفة التقديرية', 'Est. Cost'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (custCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('service_tickets', {
                'company_id': widget.ctrl.activeCompanyId,
                'branch_id': widget.ctrl.activeBranchId,
                'ticket_no': 'SRV-${DateTime.now().millisecondsSinceEpoch % 10000}',
                'customer_name': custCtrl.text.trim(),
                'device_name': devCtrl.text.trim(),
                'fault_desc': faultCtrl.text.trim(),
                'estimated_cost': double.tryParse(costCtrl.text.trim()) ?? 0,
                'created_at': AsmFormatters.isoNow(),
              });
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    custCtrl.dispose();
    devCtrl.dispose();
    faultCtrl.dispose();
    costCtrl.dispose();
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
            Tab(text: s.t('الموظفون والرواتب', 'HR & Payroll')),
            Tab(text: s.t('الأصول والإهلاك', 'Fixed Assets')),
            Tab(text: s.t('المشاريع', 'Projects')),
            Tab(text: s.t('الصيانة والخدمات', 'Service Center')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      FilledButton.icon(onPressed: _addEmployeeDialog, icon: const Icon(Icons.person_add), label: Text(s.t('إضافة موظف', 'Add Employee'))),
                      OutlinedButton.icon(
                        onPressed: () async {
                          if (_cashAccounts.isEmpty) return;
                          try {
                            final monthKey = AsmFormatters.date(DateTime.now()).substring(0, 7);
                            await AsmDatabase.instance.runMonthlyPayroll(
                              companyId: widget.ctrl.activeCompanyId,
                              branchId: widget.ctrl.activeBranchId,
                              monthKey: monthKey,
                              cashAccountId: _cashAccounts.first.id,
                              userName: widget.ctrl.activeUser?.name ?? 'HR',
                            );
                            await widget.ctrl.reloadAll();
                            _load();
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('تم صرف مسير الرواتب لشهر $monthKey', 'Payroll posted for $monthKey'))));
                          } catch (e) {
                            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
                          }
                        },
                        icon: const Icon(Icons.payments),
                        label: Text(s.t('صرف مسير رواتب الشهر', 'Run Monthly Payroll')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_employees.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._employees.map((e) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text('${e['name']} (${e['job_title']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${e['emp_code']} • ${s.t('سلفة', 'Advance')}: ${e['advances_balance']}'),
                          trailing: Text(AsmFormatters.money(((e['base_salary'] as num) + (e['allowances'] as num)).toDouble(), currency: widget.ctrl.activeCurrency)),
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _addAssetDialog, icon: const Icon(Icons.add), label: Text(s.t('إضافة أصل', 'Add Asset'))),
                  ),
                  const SizedBox(height: 12),
                  if (_assets.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._assets.map((a) {
                    final cost = (a['cost'] as num).toDouble();
                    final accum = (a['accumulated_depreciation'] as num).toDouble();
                    final curVal = cost - accum;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text('${a['name']} (${a['asset_code']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${s.t('القيمة الحالية', 'Book Value')}: ${AsmFormatters.money(curVal, currency: widget.ctrl.activeCurrency)} | ${s.t('الإهلاك', 'Accum Dep')}: ${AsmFormatters.number(accum)}'),
                        trailing: OutlinedButton(
                          onPressed: () async {
                            try {
                              await AsmDatabase.instance.postAssetDepreciation(
                                assetId: (a['id'] as num).toInt(),
                                userName: widget.ctrl.activeUser?.name ?? 'Accountant',
                              );
                              _load();
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('تم قيد الإهلاك الشهري', 'Monthly depreciation posted'))));
                            } catch (e) {
                              if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
                            }
                          },
                          child: Text(s.t('قيد إهلاك', 'Depreciate')),
                        ),
                      ),
                    );
                  }),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _addProjectDialog, icon: const Icon(Icons.add), label: Text(s.t('مشروع جديد', 'New Project'))),
                  ),
                  const SizedBox(height: 12),
                  if (_projects.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._projects.map((p) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text('${p['name']} — ${p['client_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${s.t('الميزانية', 'Budget')}: ${p['budget']} | ${s.t('الفعلي', 'Actual')}: ${p['actual_cost']}'),
                          trailing: Chip(label: Text('${p['completion_percent']}%')),
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _addTicketDialog, icon: const Icon(Icons.build), label: Text(s.t('تذكرة صيانة', 'New Ticket'))),
                  ),
                  const SizedBox(height: 12),
                  if (_tickets.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._tickets.map((t) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text('${t['ticket_no']} — ${t['device_name']} (${t['customer_name']})'),
                          subtitle: Text('${t['fault_desc']}'),
                          trailing: Chip(label: Text('${t['status']}')),
                        ),
                      )),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ManufacturingCrmScreen extends StatefulWidget {
  final AsmController ctrl;
  const ManufacturingCrmScreen({super.key, required this.ctrl});

  @override
  State<ManufacturingCrmScreen> createState() => _ManufacturingCrmScreenState();
}

class _ManufacturingCrmScreenState extends State<ManufacturingCrmScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  List<ProductModel> _products = [];
  List<Map<String, Object?>> _orders = [];
  List<Map<String, Object?>> _leads = [];
  List<Map<String, Object?>> _coupons = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final prods = await AsmDatabase.instance.getProducts(widget.ctrl.activeCompanyId);
    final ords = await d.query('production_orders', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC');
    final lds = await d.query('crm_leads', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC');
    final cps = await d.query('coupons', orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _products = prods;
        _orders = ords;
        _leads = lds;
        _coupons = cps;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _newProductionOrderDialog() async {
    if (_products.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(widget.ctrl.s.t('أضف منتجات أولاً', 'Add products first'))));
      return;
    }
    int finishedId = _products.first.id;
    final qtyCtrl = TextEditingController(text: '10');
    final laborCtrl = TextEditingController(text: '0');

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('أمر إنتاج جديد', 'New Production Order')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                value: finishedId,
                decoration: InputDecoration(labelText: widget.ctrl.s.t('المنتج النهائي', 'Finished Product')),
                items: _products.map((p) => DropdownMenuItem(value: p.id, child: Text(p.name))).toList(),
                onChanged: (v) => setD(() => finishedId = v ?? finishedId),
              ),
              const SizedBox(height: 8),
              TextField(controller: qtyCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('الكمية المخططة', 'Planned Qty'))),
              const SizedBox(height: 8),
              TextField(controller: laborCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('تكلفة العمالة والتشغيل', 'Labor & Overhead'))),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                final d = await AsmDatabase.instance.db;
                final prod = _products.firstWhere((e) => e.id == finishedId);
                await d.insert('production_orders', {
                  'company_id': widget.ctrl.activeCompanyId,
                  'branch_id': widget.ctrl.activeBranchId,
                  'order_no': 'PRD-${DateTime.now().millisecondsSinceEpoch % 10000}',
                  'finished_product_id': finishedId,
                  'finished_product_name': prod.name,
                  'qty_planned': double.tryParse(qtyCtrl.text.trim()) ?? 1,
                  'labor_cost': double.tryParse(laborCtrl.text.trim()) ?? 0,
                  'created_at': AsmFormatters.isoNow(),
                });
                Navigator.pop(ctx, true);
              },
              child: Text(widget.ctrl.s.save),
            ),
          ],
        ),
      ),
    );
    qtyCtrl.dispose();
    laborCtrl.dispose();
    if (ok == true) _load();
  }

  Future<void> _newLeadDialog() async {
    final nameCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final valCtrl = TextEditingController(text: '0');
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('فرصة بيع جديدة (CRM Lead)', 'New Sales Lead')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم العميل المحتمل', 'Lead Name'))),
            const SizedBox(height: 8),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: widget.ctrl.s.t('الهاتف', 'Phone'))),
            const SizedBox(height: 8),
            TextField(controller: valCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: widget.ctrl.s.t('قيمة الفرصة المتوقعة', 'Expected Value'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final d = await AsmDatabase.instance.db;
              await d.insert('crm_leads', {
                'company_id': widget.ctrl.activeCompanyId,
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
                'expected_value': double.tryParse(valCtrl.text.trim()) ?? 0,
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
    phoneCtrl.dispose();
    valCtrl.dispose();
    if (ok == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          tabs: [
            Tab(text: s.t('التصنيع والجودة', 'Manufacturing & QA')),
            Tab(text: s.t('فرص البيع CRM', 'CRM Pipeline')),
            Tab(text: s.t('العروض والكوبونات', 'Offers & Coupons')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _newProductionOrderDialog, icon: const Icon(Icons.factory), label: Text(s.t('أمر إنتاج جديد', 'New Order'))),
                  ),
                  const SizedBox(height: 12),
                  if (_orders.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._orders.map((o) {
                    final done = o['status'] == 'completed';
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        title: Text('${o['order_no']} — ${o['finished_product_name']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('${s.t('الكمية', 'Qty')}: ${o['qty_planned']} | ${s.t('الجودة', 'QA')}: ${o['quality_status']}'),
                        trailing: done
                            ? Chip(label: Text(s.t('مكتمل', 'Done')), backgroundColor: Colors.green.withOpacity(0.2))
                            : FilledButton(
                                onPressed: () async {
                                  final d = await AsmDatabase.instance.db;
                                  final whs = await d.query('warehouses', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId]);
                                  if (whs.isEmpty) return;
                                  try {
                                    await AsmDatabase.instance.completeProductionOrder(
                                      orderId: (o['id'] as num).toInt(),
                                      warehouseId: (whs.first['id'] as num).toInt(),
                                      wasteQty: 0,
                                      userName: widget.ctrl.activeUser?.name ?? 'Prod',
                                    );
                                    await widget.ctrl.reloadAll();
                                    _load();
                                  } catch (e) {
                                    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'), backgroundColor: Colors.red));
                                  }
                                },
                                child: Text(s.t('إتمام الإنتاج', 'Complete')),
                              ),
                      ),
                    );
                  }),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(onPressed: _newLeadDialog, icon: const Icon(Icons.person_add_alt_1), label: Text(s.t('فرصة جديدة', 'New Lead'))),
                  ),
                  const SizedBox(height: 12),
                  if (_leads.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._leads.map((l) => Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text('${l['name']} (${l['stage']})', style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${l['phone']} • ${s.t('القيمة', 'Val')}: ${l['expected_value']}'),
                          trailing: l['stage'] == 'won'
                              ? Chip(label: Text(s.t('تم التحويل لعميل', 'Converted')))
                              : OutlinedButton(
                                  onPressed: () async {
                                    final d = await AsmDatabase.instance.db;
                                    await d.insert('parties', {
                                      'company_id': widget.ctrl.activeCompanyId,
                                      'branch_id': widget.ctrl.activeBranchId,
                                      'type': 'customer',
                                      'code': 'C-${DateTime.now().millisecondsSinceEpoch % 10000}',
                                      'name': l['name'],
                                      'phone': l['phone'],
                                      'whatsapp': l['phone'],
                                      'currency': widget.ctrl.activeCurrency,
                                      'created_at': AsmFormatters.isoNow(),
                                    });
                                    await d.update('crm_leads', {'stage': 'won'}, where: 'id = ?', whereArgs: [l['id']]);
                                    await widget.ctrl.reloadAll();
                                    _load();
                                  },
                                  child: Text(s.t('تحويل لعميل', 'Convert')),
                                ),
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final codeCtrl = TextEditingController();
                        final pctCtrl = TextEditingController(text: '10');
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: Text(s.t('إضافة كوبون خصم', 'Add Coupon')),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextField(controller: codeCtrl, decoration: InputDecoration(labelText: s.t('كود الكوبون', 'Coupon Code'))),
                                const SizedBox(height: 8),
                                TextField(controller: pctCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('نسبة الخصم %', 'Discount %'))),
                              ],
                            ),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: Text(s.cancel)),
                              FilledButton(
                                onPressed: () async {
                                  if (codeCtrl.text.trim().isEmpty) return;
                                  final d = await AsmDatabase.instance.db;
                                  await d.insert('coupons', {
                                    'code': codeCtrl.text.trim().toUpperCase(),
                                    'discount_percent': double.tryParse(pctCtrl.text.trim()) ?? 10,
                                  });
                                  Navigator.pop(context, true);
                                },
                                child: Text(s.save),
                              ),
                            ],
                          ),
                        );
                        codeCtrl.dispose();
                        pctCtrl.dispose();
                        if (ok == true) _load();
                      },
                      icon: const Icon(Icons.local_offer),
                      label: Text(s.t('كوبون جديد', 'New Coupon')),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_coupons.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(s.noData))),
                  ..._coupons.map((c) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: ListTile(
                          leading: const Icon(Icons.confirmation_number),
                          title: Text('${c['code']}', style: const TextStyle(fontWeight: FontWeight.bold)),
                          trailing: Text('${c['discount_percent']}%'),
                        ),
                      )),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
