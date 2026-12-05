import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../services/ai_service.dart';
import '../state/asm_controller.dart';
import '../widgets/asm_widgets.dart';

class DashboardScreen extends StatefulWidget {
  final AsmController ctrl;
  final ValueChanged<String> onNavigate;

  const DashboardScreen({
    super.key,
    required this.ctrl,
    required this.onNavigate,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  String _aiBrief = '';
  List<InvoiceModel> _recentInvoices = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    await widget.ctrl.reloadAll();
    final brief = await AsmAiService.getDailyExecutiveBrief(
      widget.ctrl.activeCompanyId,
      widget.ctrl.activeCurrency,
      widget.ctrl.isAr,
    );
    final recent = await AsmDatabase.instance.getInvoices(widget.ctrl.activeCompanyId);
    if (mounted) {
      setState(() {
        _aiBrief = brief;
        _recentInvoices = recent.take(8).toList();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.s;
    final sum = ctrl.summary;
    final cur = ctrl.activeCurrency;
    final hide = ctrl.hideBalances;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Executive ASM AI Card
          Card(
            color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.45),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.auto_awesome, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          s.t('ASM AI — كيف كانت تجارتك اليوم؟', 'ASM AI — Daily Business Brief'),
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      TextButton(
                        onPressed: () => widget.onNavigate('ai'),
                        child: Text(s.t('اسأل AI', 'Ask AI')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const LinearProgressIndicator()
                  else
                    Text(_aiBrief, style: Theme.of(context).textTheme.bodyMedium),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Quick Actions Bar
          Text(s.quickOps, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _quickBtn(context, Icons.point_of_sale, s.t('بيع (F2)', 'Sale'), Colors.indigo, () => widget.onNavigate('pos')),
              _quickBtn(context, Icons.shopping_cart, s.t('شراء', 'Purchase'), Colors.teal, () => widget.onNavigate('purchases')),
              _quickBtn(context, Icons.south_west, s.t('قبض (F6)', 'Receipt'), Colors.green, () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AsmQuickVoucherDialog(ctrl: ctrl, initialType: 'receipt'),
                );
                if (ok == true) _load();
              }),
              _quickBtn(context, Icons.north_east, s.t('صرف (F7)', 'Expense'), Colors.orange, () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AsmQuickVoucherDialog(ctrl: ctrl, initialType: 'expense'),
                );
                if (ok == true) _load();
              }),
              _quickBtn(context, Icons.person_add, s.t('العملاء (F3)', 'Clients'), Colors.blue, () => widget.onNavigate('customers')),
              _quickBtn(context, Icons.local_shipping, s.t('الموردون', 'Suppliers'), Colors.brown, () => widget.onNavigate('suppliers')),
              _quickBtn(context, Icons.inventory_2, s.t('المنتجات (F4)', 'Products'), Colors.deepPurple, () => widget.onNavigate('inventory')),
              _quickBtn(context, Icons.bar_chart, s.t('التقارير (F8)', 'Reports'), Colors.pink, () => widget.onNavigate('reports')),
            ],
          ),
          const SizedBox(height: 18),

          // 8 Core KPIs Grid
          Text(s.t('المؤشرات الحية من قاعدة البيانات', 'Live Database KPIs'),
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final cols = constraints.maxWidth > 900 ? 4 : constraints.maxWidth > 550 ? 2 : 2;
              return GridView.count(
                crossAxisCount: cols,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: constraints.maxWidth > 900 ? 1.85 : 1.45,
                children: [
                  AsmKpiCard(
                    title: s.t('الرصيد (نقد + بنك)', 'Cash & Bank'),
                    value: AsmFormatters.money(sum.totalCashAndBank, currency: cur, hide: hide),
                    icon: Icons.account_balance_wallet,
                    color: Colors.indigo,
                    onTap: () => widget.onNavigate('cash_banks'),
                  ),
                  AsmKpiCard(
                    title: s.t('المبيعات', 'Sales'),
                    value: AsmFormatters.money(sum.totalSales, currency: cur, hide: hide),
                    icon: Icons.trending_up,
                    color: Colors.green,
                    onTap: () => widget.onNavigate('pos'),
                  ),
                  AsmKpiCard(
                    title: s.t('المشتريات', 'Purchases'),
                    value: AsmFormatters.money(sum.totalPurchases, currency: cur, hide: hide),
                    icon: Icons.shopping_bag,
                    color: Colors.teal,
                    onTap: () => widget.onNavigate('purchases'),
                  ),
                  AsmKpiCard(
                    title: s.t('صافي الربح الحقيقي', 'Real Profit'),
                    value: AsmFormatters.money(sum.realProfit, currency: cur, hide: hide),
                    icon: Icons.monetization_on,
                    color: sum.realProfit >= 0 ? Colors.green.shade700 : Colors.red,
                    onTap: () => widget.onNavigate('reports'),
                  ),
                  AsmKpiCard(
                    title: s.t('المصروفات', 'Expenses'),
                    value: AsmFormatters.money(sum.totalExpenses, currency: cur, hide: hide),
                    icon: Icons.receipt_long,
                    color: Colors.orange,
                    onTap: () => widget.onNavigate('currencies'),
                  ),
                  AsmKpiCard(
                    title: s.t('لك (العملاء)', 'Receivables'),
                    value: AsmFormatters.money(sum.receivables, currency: cur, hide: hide),
                    icon: Icons.call_received,
                    color: Colors.blue,
                    subtitle: '${sum.customerCount} ${s.t('عميل', 'clients')}',
                    onTap: () => widget.onNavigate('customers'),
                  ),
                  AsmKpiCard(
                    title: s.t('عليك (الموردون)', 'Payables'),
                    value: AsmFormatters.money(sum.payables, currency: cur, hide: hide),
                    icon: Icons.call_made,
                    color: Colors.red,
                    subtitle: '${sum.supplierCount} ${s.t('مورد', 'suppliers')}',
                    onTap: () => widget.onNavigate('suppliers'),
                  ),
                  AsmKpiCard(
                    title: s.t('قيمة المخزون', 'Inventory Value'),
                    value: AsmFormatters.money(sum.inventoryValue, currency: cur, hide: hide),
                    icon: Icons.warehouse,
                    color: Colors.purple,
                    subtitle: sum.lowStockCount > 0 ? '⚠️ ${sum.lowStockCount} ${s.t('ناقص', 'low')}' : '${sum.productCount} ${s.t('صنف', 'items')}',
                    onTap: () => widget.onNavigate('inventory'),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          // Financial Chart + Recent Transactions
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t('الملخص المالي البصري', 'Financial Overview Chart'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  AsmFinanceChart(
                    bars: [
                      (label: s.t('المبيعات', 'Sales'), value: sum.totalSales, color: Colors.green),
                      (label: s.t('المشتريات', 'Purchases'), value: sum.totalPurchases, color: Colors.teal),
                      (label: s.t('المصروفات', 'Expenses'), value: sum.totalExpenses, color: Colors.orange),
                      (label: s.t('الأرباح', 'Profit'), value: sum.realProfit, color: Colors.indigo),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.t('آخر العمليات المسجلة', 'Recent Operations'),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  if (_recentInvoices.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(child: Text(s.noData)),
                    )
                  else
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _recentInvoices.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final inv = _recentInvoices[i];
                        return ListTile(
                          dense: true,
                          leading: Icon(
                            inv.type.startsWith('sale') ? Icons.point_of_sale : Icons.shopping_bag,
                            color: inv.type.startsWith('sale') ? Colors.green : Colors.teal,
                          ),
                          title: Text('${inv.invoiceNo} — ${inv.partyName}'),
                          subtitle: Text(inv.createdAt.substring(0, 16).replaceAll('T', ' ')),
                          trailing: Text(
                            AsmFormatters.money(inv.total, currency: inv.currency, hide: hide),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickBtn(BuildContext context, IconData icon, String label, Color color, VoidCallback onTap) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: color),
      label: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      onPressed: onTap,
    );
  }
}
