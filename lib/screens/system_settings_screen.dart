import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/theme/asm_theme.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../state/asm_controller.dart';

class SettingsModulesScreen extends StatefulWidget {
  final AsmController ctrl;
  const SettingsModulesScreen({super.key, required this.ctrl});

  @override
  State<SettingsModulesScreen> createState() => _SettingsModulesScreenState();
}

class _SettingsModulesScreenState extends State<SettingsModulesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    super.dispose();
  }

  Future<void> _editCompanyDialog() async {
    final comp = widget.ctrl.activeCompany;
    if (comp == null) return;
    final nameCtrl = TextEditingController(text: comp.name);
    final phoneCtrl = TextEditingController(text: comp.phone);
    final taxCtrl = TextEditingController(text: comp.taxNumber);
    final addrCtrl = TextEditingController(text: comp.address);

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('إعدادات الشركة الحالية', 'Edit Company')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم الشركة', 'Company Name'))),
            const SizedBox(height: 8),
            TextField(controller: phoneCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الهاتف', 'Phone'))),
            const SizedBox(height: 8),
            TextField(controller: taxCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الرقم الضريبي', 'Tax Number'))),
            const SizedBox(height: 8),
            TextField(controller: addrCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('العنوان', 'Address'))),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(widget.ctrl.s.cancel)),
          FilledButton(
            onPressed: () async {
              final d = await AsmDatabase.instance.db;
              await d.update(
                'companies',
                {
                  'name': nameCtrl.text.trim(),
                  'phone': phoneCtrl.text.trim(),
                  'tax_number': taxCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                },
                where: 'id = ?',
                whereArgs: [comp.id],
              );
              Navigator.pop(context, true);
            },
            child: Text(widget.ctrl.s.save),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    taxCtrl.dispose();
    addrCtrl.dispose();
    if (ok == true) widget.ctrl.reloadAll();
  }

  Future<void> _addUserDialog() async {
    final nameCtrl = TextEditingController();
    UserRole role = UserRole.sales;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(widget.ctrl.s.t('إضافة مستخدم وصلاحية', 'Add User & Role')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('اسم المستخدم', 'Username'))),
              const SizedBox(height: 10),
              DropdownButtonFormField<UserRole>(
                value: role,
                items: UserRole.values.map((r) => DropdownMenuItem(value: r, child: Text(r.label(widget.ctrl.isAr)))).toList(),
                onChanged: (v) => setD(() => role = v ?? UserRole.sales),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                if (nameCtrl.text.trim().isEmpty) return;
                final d = await AsmDatabase.instance.db;
                await d.insert('users', {
                  'company_id': widget.ctrl.activeCompanyId,
                  'branch_id': widget.ctrl.activeBranchId,
                  'name': nameCtrl.text.trim(),
                  'role': role.code,
                  'can_delete': role == UserRole.owner || role == UserRole.manager ? 1 : 0,
                  'can_close_period': role == UserRole.owner || role == UserRole.accountant ? 1 : 0,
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
    nameCtrl.dispose();
    if (ok == true) widget.ctrl.reloadAll();
  }

  Future<void> _exportBackup() async {
    final keyCtrl = TextEditingController();
    final key = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(widget.ctrl.s.t('تشفير النسخة الاحتياطية', 'Encrypt Backup')),
        content: TextField(
          controller: keyCtrl,
          obscureText: true,
          decoration: InputDecoration(labelText: widget.ctrl.s.t('كلمة التشفير (اتركها فارغة لنسخة عادية)', 'Encryption Key (optional)')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(widget.ctrl.s.cancel)),
          FilledButton(onPressed: () => Navigator.pop(context, keyCtrl.text.trim()), child: Text(widget.ctrl.s.confirm)),
        ],
      ),
    );
    keyCtrl.dispose();
    if (key == null) return;

    final jsonStr = await AsmDatabase.instance.exportBackupJson(encryptionKey: key);
    final dir = await getApplicationDocumentsDirectory();
    final filePath = p.join(dir.path, 'asm_backup_${DateTime.now().millisecondsSinceEpoch}.json');
    await File(filePath).writeAsString(jsonStr);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${widget.ctrl.s.t('تم حفظ النسخة الاحتياطية في', 'Backup saved to')}: $filePath')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.s;

    return Column(
      children: [
        TabBar(
          controller: _tabCtrl,
          isScrollable: true,
          tabs: [
            Tab(text: s.t('الشركة والفروع والمستخدمون', 'Company & RBAC')),
            Tab(text: s.t('مدير الوحدات الذكي', 'Module Manager')),
            Tab(text: s.t('الواجهة والثيمات', 'UI & Theme')),
            Tab(text: s.t('الأمان والنسخ الاحتياطي', 'Security & Backup')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabCtrl,
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      title: Text(ctrl.activeCompany?.name ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                      subtitle: Text('${s.t('العملة الأساسية', 'Base')}: ${ctrl.activeCompany?.baseCurrency}'),
                      trailing: OutlinedButton(onPressed: _editCompanyDialog, child: Text(s.edit)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: ctrl.branches.any((b) => b.id == ctrl.activeBranchId) ? ctrl.activeBranchId : null,
                    decoration: InputDecoration(labelText: s.t('الفرع النشط', 'Active Branch')),
                    items: ctrl.branches.map((b) => DropdownMenuItem(value: b.id, child: Text(b.name))).toList(),
                    onChanged: (v) {
                      if (v != null) ctrl.switchContext(branchId: v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: ctrl.currencies.any((c) => c.code == ctrl.activeCurrency) ? ctrl.activeCurrency : null,
                    decoration: InputDecoration(labelText: s.t('العملة النشطة', 'Active Currency')),
                    items: ctrl.currencies.map((c) => DropdownMenuItem(value: c.code, child: Text('${c.code} (${c.nameAr})'))).toList(),
                    onChanged: (v) {
                      if (v != null) ctrl.switchContext(currency: v);
                    },
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.t('المستخدمون وتبديل الدور (RBAC)', 'Users & Role Switcher'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      FilledButton.icon(onPressed: _addUserDialog, icon: const Icon(Icons.person_add), label: Text(s.add)),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...ctrl.users.map((u) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: RadioListTile<int>(
                          value: u.id,
                          groupValue: ctrl.activeUserId,
                          title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(u.role.label(ctrl.isAr)),
                          onChanged: (v) {
                            if (v != null) ctrl.switchContext(userId: v);
                          },
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Text(s.t('فعّل أو عطّل أي وحدة عمل حسب حاجة نشاطك:', 'Enable/Disable ERP modules dynamically:')),
                  const SizedBox(height: 10),
                  ...ctrl.modules.map((m) => Card(
                        margin: const EdgeInsets.only(bottom: 6),
                        child: SwitchListTile(
                          title: Text(ctrl.isAr ? m.titleAr : m.titleEn, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text(m.isImplemented ? s.t('جاهزة ومتصلة بقاعدة البيانات', 'Active & DB-Connected') : s.t('غير مفعلة', 'Disabled')),
                          value: m.isEnabled,
                          onChanged: m.moduleKey == 'dashboard' ? null : (v) => ctrl.toggleModule(m.moduleKey, enabled: v),
                        ),
                      )),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  SwitchListTile(
                    title: Text(s.t('اللغة العربية (RTL)', 'Arabic RTL')),
                    value: ctrl.isAr,
                    onChanged: (v) => ctrl.setLanguage(v),
                  ),
                  SwitchListTile(
                    title: Text(s.t('الوضع الليلي (Dark Mode)', 'Dark Mode')),
                    value: ctrl.themeMode == ThemeMode.dark,
                    onChanged: (v) => ctrl.setTheme(mode: v ? ThemeMode.dark : ThemeMode.light),
                  ),
                  SwitchListTile(
                    title: Text(s.t('وضع الكمبيوتر (Desktop Mode)', 'Desktop Mode')),
                    value: ctrl.forceDesktopMode,
                    onChanged: (v) => ctrl.setUiPrefs(desktop: v),
                  ),
                  SwitchListTile(
                    title: Text(s.t('كثافة مضغوطة', 'Compact Density')),
                    value: ctrl.compactDensity,
                    onChanged: (v) => ctrl.setUiPrefs(compact: v),
                  ),
                  const SizedBox(height: 12),
                  Text(s.t('ألوان وثيمات ASM:', 'Theme Presets:'), style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: AsmThemePreset.values
                        .map((pr) => ChoiceChip(
                              label: Text(AsmTheme.presetLabel(pr, ctrl.isAr)),
                              selected: ctrl.themePreset == pr,
                              avatar: CircleAvatar(backgroundColor: AsmTheme.seedColor(pr), radius: 8),
                              onSelected: (_) => ctrl.setTheme(preset: pr),
                            ))
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  Text('${s.t('حجم الخط', 'Font Scale')}: ${(ctrl.fontScale * 100).round()}%'),
                  Slider(
                    value: ctrl.fontScale,
                    min: 0.85,
                    max: 1.25,
                    divisions: 8,
                    onChanged: (v) => ctrl.setUiPrefs(font: v),
                  ),
                  SwitchListTile(
                    title: Text(s.t('منع بيع كمية غير متاحة بالمخزون', 'Prevent Negative Stock Sale')),
                    value: ctrl.preventNegativeStock,
                    onChanged: (v) => ctrl.setUiPrefs(negStock: v),
                  ),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.pin),
                      title: Text(s.t('رمز القفل PIN', 'Security PIN Lock')),
                      subtitle: Text(ctrl.pinHash.isEmpty ? s.t('غير مفعل', 'Disabled') : s.t('مفعل', 'Enabled')),
                      trailing: FilledButton(
                        onPressed: () async {
                          final pCtrl = TextEditingController();
                          final val = await showDialog<String>(
                            context: context,
                            builder: (_) => AlertDialog(
                              title: Text(s.t('تعيين / إزالة PIN', 'Set / Clear PIN')),
                              content: TextField(controller: pCtrl, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: s.t('أدخل PIN جديد (أو اتركه فارغاً للإزالة)', 'New PIN (blank to remove)'))),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
                                FilledButton(onPressed: () => Navigator.pop(context, pCtrl.text.trim()), child: Text(s.save)),
                              ],
                            ),
                          );
                          pCtrl.dispose();
                          if (val != null) await ctrl.setPin(val);
                        },
                        child: Text(s.edit),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.backup),
                      title: Text(s.t('نسخ احتياطي محلي مشفر (JSON + SHA-256)', 'Encrypted Local Backup')),
                      trailing: FilledButton.icon(onPressed: _exportBackup, icon: const Icon(Icons.download), label: Text(s.t('تصدير', 'Export'))),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class SystemDoctorScreen extends StatefulWidget {
  final AsmController ctrl;
  const SystemDoctorScreen({super.key, required this.ctrl});

  @override
  State<SystemDoctorScreen> createState() => _SystemDoctorScreenState();
}

class _SystemDoctorScreenState extends State<SystemDoctorScreen> {
  List<({String title, bool ok, String detail})> _checks = [];
  List<Map<String, Object?>> _auditLogs = [];
  List<Map<String, Object?>> _deletedInvoices = [];

  @override
  void initState() {
    super.initState();
    _runDoctor();
  }

  Future<void> _runDoctor() async {
    final checks = await AsmDatabase.instance.runSystemDoctor(widget.ctrl.activeCompanyId);
    final d = await AsmDatabase.instance.db;
    final logs = await d.query('audit_log', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC', limit: 60);
    final trash = await d.query('invoices', where: 'company_id = ? AND is_deleted = 1', whereArgs: [widget.ctrl.activeCompanyId], orderBy: 'id DESC');
    if (mounted) {
      setState(() {
        _checks = checks;
        _auditLogs = logs;
        _deletedInvoices = trash;
      });
    }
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
            Text(s.t('ASM System Doctor — فحص صحة النظام', 'ASM System Doctor'), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            FilledButton.icon(onPressed: _runDoctor, icon: const Icon(Icons.refresh), label: Text(s.t('إعادة الفحص', 'Re-scan'))),
          ],
        ),
        const SizedBox(height: 12),
        ..._checks.map((c) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: Icon(c.ok ? Icons.check_circle : Icons.warning, color: c.ok ? Colors.green : Colors.orange),
                title: Text(c.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(c.detail),
              ),
            )),
        const SizedBox(height: 18),
        Text(s.t('سلة المحذوفات (${_deletedInvoices.length})', 'Trash Recovery'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        if (_deletedInvoices.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(16), child: Center(child: Text(s.noData))))
        else
          ..._deletedInvoices.map((inv) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text('${inv['invoice_no']} — ${inv['party_name']}'),
                  subtitle: Text('${inv['total']} ${inv['currency']}'),
                ),
              )),
        const SizedBox(height: 18),
        Text(s.t('سجل التدقيق Audit Log (${_auditLogs.length})', 'Immutable Audit Log'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        ..._auditLogs.map((l) => Card(
              margin: const EdgeInsets.only(bottom: 6),
              child: ListTile(
                dense: true,
                title: Text('${l['action']} • ${l['entity_type']} #${l['entity_id'] ?? ''}'),
                subtitle: Text('${l['user_name']} • ${l['new_value']} ${l['old_value']}'),
                trailing: Text('${l['created_at']}'.substring(0, 16)),
              ),
            )),
      ],
    );
  }
}
