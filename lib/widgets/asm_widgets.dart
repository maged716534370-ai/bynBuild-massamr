import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';

class AsmKpiCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  final String? subtitle;

  const AsmKpiCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: color, size: 20),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(color: color),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AsmFinanceChart extends StatelessWidget {
  final List<({String label, double value, Color color})> bars;

  const AsmFinanceChart({super.key, required this.bars});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 170,
      child: CustomPaint(
        painter: _BarChartPainter(bars, Theme.of(context).colorScheme.onSurfaceVariant),
        child: Container(),
      ),
    );
  }
}

class _BarChartPainter extends CustomPainter {
  final List<({String label, double value, Color color})> bars;
  final Color labelColor;

  _BarChartPainter(this.bars, this.labelColor);

  @override
  void paint(Canvas canvas, Size size) {
    if (bars.isEmpty) return;
    final maxVal = max(1.0, bars.map((e) => e.value.abs()).reduce(max));
    final slotW = size.width / bars.length;
    final barW = min(44.0, slotW * 0.45);
    final chartH = size.height - 32;

    for (var i = 0; i < bars.length; i++) {
      final b = bars[i];
      final ratio = (b.value.abs() / maxVal).clamp(0.0, 1.0);
      final h = max(4.0, ratio * (chartH - 22));
      final left = i * slotW + (slotW - barW) / 2;
      final top = chartH - h;

      final paint = Paint()
        ..color = b.color
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(left, top, barW, h), const Radius.circular(8)),
        paint,
      );

      final tp = TextPainter(
        text: TextSpan(
          text: b.label,
          style: TextStyle(color: labelColor, fontSize: 11, fontWeight: FontWeight.w600),
        ),
        textDirection: TextDirection.rtl,
      )..layout(maxWidth: slotW);
      tp.paint(canvas, Offset(i * slotW + (slotW - tp.width) / 2, chartH + 8));

      final vp = TextPainter(
        text: TextSpan(
          text: AsmFormatters.number(b.value, decimals: 0),
          style: TextStyle(color: b.color, fontSize: 10, fontWeight: FontWeight.bold),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: slotW);
      vp.paint(canvas, Offset(i * slotW + (slotW - vp.width) / 2, max(0, top - 16)));
    }
  }

  @override
  bool shouldRepaint(covariant _BarChartPainter oldDelegate) => true;
}

class AsmPinLockScreen extends StatefulWidget {
  final AsmController ctrl;
  const AsmPinLockScreen({super.key, required this.ctrl});

  @override
  State<AsmPinLockScreen> createState() => _AsmPinLockScreenState();
}

class _AsmPinLockScreenState extends State<AsmPinLockScreen> {
  final _pinCtrl = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _pinCtrl.dispose();
    super.dispose();
  }

  void _unlock() {
    final lockedUntil = widget.ctrl.lockoutUntil;
    if (lockedUntil != null && DateTime.now().isBefore(lockedUntil)) {
      final secs = lockedUntil.difference(DateTime.now()).inSeconds + 1;
      setState(() => _error = widget.ctrl.s.t('تم القفل مؤقتاً لمدة $secs ثانية', 'Temporarily locked for $secs s'));
      return;
    }
    if (widget.ctrl.verifyPin(_pinCtrl.text.trim())) {
      _pinCtrl.clear();
    } else {
      setState(() => _error = widget.ctrl.s.t('رمز PIN غير صحيح', 'Invalid PIN'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Card(
            margin: const EdgeInsets.all(20),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.lock_outline, size: 48, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(s.appTitle, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(s.t('أدخل رمز PIN للمتابعة', 'Enter PIN to unlock')),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _pinCtrl,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    onSubmitted: (_) => _unlock(),
                    decoration: InputDecoration(
                      labelText: 'PIN',
                      errorText: _error.isEmpty ? null : _error,
                      prefixIcon: const Icon(Icons.password),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _unlock,
                      icon: const Icon(Icons.lock_open),
                      label: Text(s.t('فتح التطبيق', 'Unlock')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AsmGlobalSearchDialog extends StatefulWidget {
  final AsmController ctrl;
  final void Function(String route) onNavigate;
  const AsmGlobalSearchDialog({super.key, required this.ctrl, required this.onNavigate});

  @override
  State<AsmGlobalSearchDialog> createState() => _AsmGlobalSearchDialogState();
}

class _AsmGlobalSearchDialogState extends State<AsmGlobalSearchDialog> {
  final _searchCtrl = TextEditingController();
  List<Map<String, Object?>> _results = [];
  bool _loading = false;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch(String q) async {
    setState(() => _loading = true);
    final res = await AsmDatabase.instance.globalSearch(widget.ctrl.activeCompanyId, q);
    if (mounted) {
      setState(() {
        _results = res;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return AlertDialog(
      title: Text(s.t('البحث الشامل ASM Global Search', 'ASM Global Search')),
      content: SizedBox(
        width: 520,
        height: 400,
        child: Column(
          children: [
            TextField(
              controller: _searchCtrl,
              autofocus: true,
              onChanged: _runSearch,
              decoration: InputDecoration(
                hintText: s.t('مثال: محمد 2500 أو > 100000 أو رقم فاتورة...', 'e.g. Ali 2500, > 100000, SKU...'),
                prefixIcon: const Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            Expanded(
              child: _results.isEmpty
                  ? Center(child: Text(s.t('ابحث في العملاء، الموردين، الفواتير، المنتجات', 'Search customers, suppliers, invoices, products')))
                  : ListView.separated(
                      itemCount: _results.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (_, i) {
                        final r = _results[i];
                        return ListTile(
                          leading: Chip(label: Text('${r['kind']}')),
                          title: Text('${r['title']}'),
                          subtitle: Text('${r['subtitle']}'),
                          onTap: () {
                            Navigator.pop(context);
                            widget.onNavigate('${r['route']}');
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.close)),
      ],
    );
  }
}

class AsmQuickVoucherDialog extends StatefulWidget {
  final AsmController ctrl;
  final String initialType; // 'receipt', 'payment', 'expense'
  const AsmQuickVoucherDialog({super.key, required this.ctrl, required this.initialType});

  @override
  State<AsmQuickVoucherDialog> createState() => _AsmQuickVoucherDialogState();
}

class _AsmQuickVoucherDialogState extends State<AsmQuickVoucherDialog> {
  late String _type;
  final _amountCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController(text: 'تشغيلي');
  final _notesCtrl = TextEditingController();
  List<PartyModel> _parties = [];
  List<CashAccountModel> _cashAccounts = [];
  int? _selectedPartyId;
  int? _selectedCashId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    _loadData();
  }

  Future<void> _loadData() async {
    final d = await AsmDatabase.instance.db;
    final partyType = _type == 'payment' ? 'supplier' : 'customer';
    final parties = await AsmDatabase.instance.getParties(widget.ctrl.activeCompanyId, partyType);
    final cashRows = await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId]);
    final cash = cashRows.map(CashAccountModel.fromMap).toList();
    if (mounted) {
      setState(() {
        _parties = parties;
        _cashAccounts = cash;
        _selectedPartyId = parties.isNotEmpty ? parties.first.id : null;
        _selectedCashId = cash.isNotEmpty ? cash.first.id : null;
      });
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _categoryCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amt = double.tryParse(_amountCtrl.text.trim()) ?? 0;
    if (amt <= 0 || _selectedCashId == null) return;
    setState(() => _saving = true);
    try {
      final party = asmFirstOrNull(_parties, (p) => p.id == _selectedPartyId);
      await AsmDatabase.instance.postVoucher(
        companyId: widget.ctrl.activeCompanyId,
        branchId: widget.ctrl.activeBranchId,
        type: _type,
        partyId: _type == 'expense' ? null : _selectedPartyId,
        partyName: _type == 'expense' ? '' : (party?.name ?? ''),
        cashAccountId: _selectedCashId!,
        category: _type == 'expense' ? _categoryCtrl.text.trim() : '',
        currency: widget.ctrl.activeCurrency,
        exchangeRate: 1,
        amount: amt,
        userName: widget.ctrl.activeUser?.name ?? 'User',
        notes: _notesCtrl.text.trim(),
      );
      await widget.ctrl.reloadAll();
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    return AlertDialog(
      title: Text(
        _type == 'receipt'
            ? s.t('سند قبض سريع', 'Quick Receipt')
            : _type == 'payment'
                ? s.t('سند صرف لمورد', 'Supplier Payment')
                : s.t('تسجيل مصروف', 'Record Expense'),
      ),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<String>(
                segments: [
                  ButtonSegment(value: 'receipt', label: Text(s.t('قبض', 'Receipt'))),
                  ButtonSegment(value: 'payment', label: Text(s.t('صرف مورد', 'Pay'))),
                  ButtonSegment(value: 'expense', label: Text(s.t('مصروف', 'Expense'))),
                ],
                selected: {_type},
                onSelectionChanged: (v) {
                  setState(() => _type = v.first);
                  _loadData();
                },
              ),
              const SizedBox(height: 12),
              if (_type != 'expense')
                DropdownButtonFormField<int>(
                  value: _selectedPartyId,
                  decoration: InputDecoration(labelText: _type == 'receipt' ? s.t('العميل', 'Customer') : s.t('المورد', 'Supplier')),
                  items: _parties
                      .map((p) => DropdownMenuItem(value: p.id, child: Text('${p.name} (${AsmFormatters.number(p.balance)})')))
                      .toList(),
                  onChanged: (v) => setState(() => _selectedPartyId = v),
                ),
              if (_type == 'expense')
                TextField(
                  controller: _categoryCtrl,
                  decoration: InputDecoration(labelText: s.t('تصنيف المصروف (إيجار، كهرباء، رواتب...)', 'Expense Category')),
                ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: _selectedCashId,
                decoration: InputDecoration(labelText: s.t('الصندوق / البنك', 'Cashbox / Bank')),
                items: _cashAccounts
                    .map((c) => DropdownMenuItem(value: c.id, child: Text('${c.name} (${AsmFormatters.number(c.balance)})')))
                    .toList(),
                onChanged: (v) => setState(() => _selectedCashId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: '${s.t('المبلغ', 'Amount')} (${widget.ctrl.activeCurrency})'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _notesCtrl,
                decoration: InputDecoration(labelText: s.t('ملاحظات', 'Notes')),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(s.confirm),
        ),
      ],
    );
  }
}

class NavDestinationItem {
  final String keyName;
  final String moduleKey;
  final String groupAr;
  final String groupEn;
  final String titleAr;
  final String titleEn;
  final IconData icon;

  const NavDestinationItem({
    required this.keyName,
    required this.moduleKey,
    required this.groupAr,
    required this.groupEn,
    required this.titleAr,
    required this.titleEn,
    required this.icon,
  });
}

class AsmNavigationCatalog {
  static const List<NavDestinationItem> items = [
    NavDestinationItem(keyName: 'dashboard', moduleKey: 'dashboard', groupAr: 'الرئيسية والإدارة', groupEn: 'Home & Management', titleAr: 'الرئيسية Dashboard', titleEn: 'Dashboard', icon: Icons.dashboard_rounded),
    NavDestinationItem(keyName: 'reports', moduleKey: 'reports', groupAr: 'الرئيسية والإدارة', groupEn: 'Home & Management', titleAr: 'التقارير والتحليلات', titleEn: 'Reports & BI', icon: Icons.analytics_rounded),
    NavDestinationItem(keyName: 'ai', moduleKey: 'asm_ai', groupAr: 'الرئيسية والإدارة', groupEn: 'Home & Management', titleAr: 'ASM AI الذكي', titleEn: 'ASM AI Copilot', icon: Icons.auto_awesome),
    NavDestinationItem(keyName: 'pos', moduleKey: 'pos', groupAr: 'التجارة والمبيعات', groupEn: 'Commerce & Sales', titleAr: 'نقطة البيع والمبيعات', titleEn: 'POS & Sales', icon: Icons.point_of_sale_rounded),
    NavDestinationItem(keyName: 'purchases', moduleKey: 'purchases', groupAr: 'التجارة والمبيعات', groupEn: 'Commerce & Sales', titleAr: 'المشتريات والمطابقة', titleEn: 'Purchases', icon: Icons.shopping_bag_rounded),
    NavDestinationItem(keyName: 'customers', moduleKey: 'customers', groupAr: 'التجارة والمبيعات', groupEn: 'Commerce & Sales', titleAr: 'العملاء والديون', titleEn: 'Customers & Debts', icon: Icons.people_alt_rounded),
    NavDestinationItem(keyName: 'suppliers', moduleKey: 'suppliers', groupAr: 'التجارة والمبيعات', groupEn: 'Commerce & Sales', titleAr: 'الموردون', titleEn: 'Suppliers', icon: Icons.local_shipping_rounded),
    NavDestinationItem(keyName: 'inventory', moduleKey: 'inventory', groupAr: 'المخزون والمستودعات', groupEn: 'Inventory & WMS', titleAr: 'المنتجات والمستودعات', titleEn: 'Inventory & WMS', icon: Icons.inventory_2_rounded),
    NavDestinationItem(keyName: 'accounting', moduleKey: 'accounting', groupAr: 'المالية والمحاسبة', groupEn: 'Finance & Ledger', titleAr: 'المحاسبة العامة', titleEn: 'Accounting', icon: Icons.account_balance_wallet_rounded),
    NavDestinationItem(keyName: 'cash_banks', moduleKey: 'cash_banks', groupAr: 'المالية والمحاسبة', groupEn: 'Finance & Ledger', titleAr: 'الصناديق والبنوك', titleEn: 'Cash & Banks', icon: Icons.account_balance_rounded),
    NavDestinationItem(keyName: 'currencies', moduleKey: 'currencies', groupAr: 'المالية والمحاسبة', groupEn: 'Finance & Ledger', titleAr: 'العملات والمصروفات', titleEn: 'Currencies & Expenses', icon: Icons.currency_exchange_rounded),
    NavDestinationItem(keyName: 'business_ops', moduleKey: 'hr_payroll', groupAr: 'الأعمال والمتقدمة', groupEn: 'Business & Operations', titleAr: 'الموظفون والأصول والمشاريع', titleEn: 'HR, Assets & Projects', icon: Icons.business_center_rounded),
    NavDestinationItem(keyName: 'manufacturing', moduleKey: 'manufacturing', groupAr: 'الأعمال والمتقدمة', groupEn: 'Business & Operations', titleAr: 'التصنيع والجودة وCRM', titleEn: 'Manufacturing & CRM', icon: Icons.precision_manufacturing_rounded),
    NavDestinationItem(keyName: 'whatsapp', moduleKey: 'whatsapp', groupAr: 'التواصل', groupEn: 'Communication', titleAr: 'مركز WhatsApp', titleEn: 'WhatsApp Center', icon: Icons.chat_rounded),
    NavDestinationItem(keyName: 'settings', moduleKey: 'dashboard', groupAr: 'النظام والمطور', groupEn: 'System & Developer', titleAr: 'الإعدادات ومدير الوحدات', titleEn: 'Settings & Modules', icon: Icons.settings_rounded),
    NavDestinationItem(keyName: 'doctor', moduleKey: 'system_doctor', groupAr: 'النظام والمطور', groupEn: 'System & Developer', titleAr: 'طبيب النظام والتدقيق', titleEn: 'System Doctor & Audit', icon: Icons.health_and_safety_rounded),
  ];
}

class AsmAppShell extends StatelessWidget {
  final AsmController ctrl;
  final String currentRoute;
  final ValueChanged<String> onSelectRoute;
  final Widget child;

  const AsmAppShell({
    super.key,
    required this.ctrl,
    required this.currentRoute,
    required this.onSelectRoute,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= 960 || ctrl.forceDesktopMode;
    final s = ctrl.s;

    final visibleNav = AsmNavigationCatalog.items
        .where((item) => ctrl.isModuleEnabled(item.moduleKey) && ctrl.hasRoleAccess(item.moduleKey))
        .toList();

    final scaffold = Scaffold(
      appBar: AppBar(
        titleSpacing: 12,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'ASM',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    ctrl.activeCompany?.name ?? s.appTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${ctrl.activeBranch?.name ?? ''} • ${ctrl.activeCurrency} • ${ctrl.activeUser?.role.label(ctrl.isAr) ?? ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: s.t('بحث شامل (F5 / Ctrl+F)', 'Global Search'),
            icon: const Icon(Icons.search_rounded),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AsmGlobalSearchDialog(ctrl: ctrl, onNavigate: onSelectRoute),
            ),
          ),
          IconButton(
            tooltip: s.t('إخفاء/إظهار الأرصدة', 'Toggle Hide Balances'),
            icon: Icon(ctrl.hideBalances ? Icons.visibility_off : Icons.visibility),
            onPressed: () => ctrl.setUiPrefs(hideBal: !ctrl.hideBalances),
          ),
          if (ctrl.pendingSyncCount > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Chip(
                label: Text('${ctrl.pendingSyncCount}'),
                avatar: const Icon(Icons.sync, size: 16),
              ),
            ),
          if (ctrl.pinHash.isNotEmpty)
            IconButton(
              tooltip: s.t('قفل التطبيق', 'Lock App'),
              icon: const Icon(Icons.lock_outline),
              onPressed: ctrl.lockApp,
            ),
        ],
      ),
      drawer: isDesktop ? null : Drawer(child: Builder(builder: (drawerCtx) => _buildSidebar(drawerCtx, visibleNav))),
      body: Column(
        children: [
          if (ctrl.showOfflineBanner)
            Container(
              width: double.infinity,
              color: Colors.amber.shade800,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.cloud_off, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.offlineBanner,
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: isDesktop
                ? Row(
                    children: [
                      SizedBox(
                        width: 260,
                        child: Material(
                          elevation: 1,
                          child: _buildSidebar(context, visibleNav),
                        ),
                      ),
                      const VerticalDivider(width: 1),
                      Expanded(child: child),
                    ],
                  )
                : child,
          ),
        ],
      ),
      bottomNavigationBar: isDesktop
          ? null
          : NavigationBar(
              selectedIndex: _mobileNavIndex(currentRoute),
              onDestinationSelected: (idx) {
                const routes = ['dashboard', 'pos', 'customers', 'reports', 'settings'];
                onSelectRoute(routes[idx]);
              },
              destinations: [
                NavigationDestination(icon: const Icon(Icons.dashboard_outlined), selectedIcon: const Icon(Icons.dashboard), label: s.home),
                NavigationDestination(icon: const Icon(Icons.point_of_sale_outlined), selectedIcon: const Icon(Icons.point_of_sale), label: s.t('البيع', 'POS')),
                NavigationDestination(icon: const Icon(Icons.people_outline), selectedIcon: const Icon(Icons.people), label: s.t('العملاء', 'Clients')),
                NavigationDestination(icon: const Icon(Icons.analytics_outlined), selectedIcon: const Icon(Icons.analytics), label: s.t('التقارير', 'Reports')),
                NavigationDestination(icon: const Icon(Icons.tune_outlined), selectedIcon: const Icon(Icons.tune), label: s.t('الإعدادات', 'Settings')),
              ],
            ),
    );

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.f2): () => onSelectRoute('pos'),
        const SingleActivator(LogicalKeyboardKey.f3): () => onSelectRoute('customers'),
        const SingleActivator(LogicalKeyboardKey.f4): () => onSelectRoute('inventory'),
        const SingleActivator(LogicalKeyboardKey.f5): () => showDialog(
              context: context,
              builder: (_) => AsmGlobalSearchDialog(ctrl: ctrl, onNavigate: onSelectRoute),
            ),
        const SingleActivator(LogicalKeyboardKey.f6): () => showDialog(
              context: context,
              builder: (_) => AsmQuickVoucherDialog(ctrl: ctrl, initialType: 'receipt'),
            ),
        const SingleActivator(LogicalKeyboardKey.f7): () => showDialog(
              context: context,
              builder: (_) => AsmQuickVoucherDialog(ctrl: ctrl, initialType: 'expense'),
            ),
        const SingleActivator(LogicalKeyboardKey.f8): () => onSelectRoute('reports'),
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): () => showDialog(
              context: context,
              builder: (_) => AsmGlobalSearchDialog(ctrl: ctrl, onNavigate: onSelectRoute),
            ),
      },
      child: Focus(autofocus: true, child: scaffold),
    );
  }

  int _mobileNavIndex(String route) {
    switch (route) {
      case 'dashboard':
        return 0;
      case 'pos':
        return 1;
      case 'customers':
        return 2;
      case 'reports':
        return 3;
      case 'settings':
        return 4;
      default:
        return 0;
    }
  }

  Widget _buildSidebar(BuildContext context, List<NavDestinationItem> visibleNav) {
    final groups = <String, List<NavDestinationItem>>{};
    for (final it in visibleNav) {
      final g = ctrl.isAr ? it.groupAr : it.groupEn;
      groups.putIfAbsent(g, () => []).add(it);
    }

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              'ASM OS 2026',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900),
            ),
          ),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Text(
                entry.key,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
            ),
            for (final item in entry.value)
              ListTile(
                dense: true,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                selected: currentRoute == item.keyName,
                selectedTileColor: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.5),
                leading: Icon(item.icon, size: 20),
                title: Text(ctrl.isAr ? item.titleAr : item.titleEn),
                onTap: () {
                  if (Scaffold.maybeOf(context)?.isDrawerOpen ?? false) {
                    Navigator.pop(context);
                  }
                  onSelectRoute(item.keyName);
                },
              ),
          ],
        ],
      ),
    );
  }
}
