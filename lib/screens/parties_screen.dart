import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../services/pdf_service.dart';
import '../services/whatsapp_service.dart';
import '../state/asm_controller.dart';

class PartiesScreen extends StatefulWidget {
  final AsmController ctrl;
  final String partyType; // 'customer' or 'supplier'
  const PartiesScreen({super.key, required this.ctrl, required this.partyType});

  @override
  State<PartiesScreen> createState() => _PartiesScreenState();
}

class _PartiesScreenState extends State<PartiesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabCtrl;
  final _searchCtrl = TextEditingController();
  List<PartyModel> _parties = [];
  List<Map<String, Object?>> _installments = [];

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _load();
  }

  @override
  void didUpdateWidget(covariant PartiesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.partyType != widget.partyType) {
      _load();
    }
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final list = await AsmDatabase.instance.getParties(
      widget.ctrl.activeCompanyId,
      widget.partyType,
      query: _searchCtrl.text.trim(),
    );
    final inst = await d.rawQuery('''
      SELECT i.*, p.name AS party_name, p.phone AS party_phone
      FROM installments i
      JOIN parties p ON p.id = i.party_id
      WHERE i.company_id = ? AND i.status != 'paid'
      ORDER BY i.due_date ASC
    ''', [widget.ctrl.activeCompanyId]);

    if (mounted) {
      setState(() {
        _parties = list;
        _installments = inst;
      });
    }
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _addOrEditParty([PartyModel? existing]) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final phoneCtrl = TextEditingController(text: existing?.phone ?? '');
    final waCtrl = TextEditingController(text: existing?.whatsapp ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final limitCtrl = TextEditingController(text: (existing?.creditLimit ?? 0).toString());
    final catCtrl = TextEditingController(text: existing?.category ?? 'عام');
    final notesCtrl = TextEditingController(text: existing?.notes ?? '');
    String currency = existing?.currency ?? widget.ctrl.activeCurrency;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(existing == null
              ? (widget.partyType == 'customer' ? widget.ctrl.s.t('إضافة عميل جديد', 'Add Customer') : widget.ctrl.s.t('إضافة مورد جديد', 'Add Supplier'))
              : widget.ctrl.s.t('تعديل البيانات', 'Edit Record')),
          content: SingleChildScrollView(
            child: SizedBox(
              width: 380,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('الاسم *', 'Name *'))),
                  const SizedBox(height: 8),
                  TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: widget.ctrl.s.t('رقم الهاتف', 'Phone'))),
                  const SizedBox(height: 8),
                  TextField(controller: waCtrl, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'WhatsApp')),
                  const SizedBox(height: 8),
                  TextField(controller: addrCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('العنوان', 'Address'))),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: widget.ctrl.currencies.any((c) => c.code == currency) ? currency : null,
                          decoration: InputDecoration(labelText: widget.ctrl.s.t('العملة', 'Currency')),
                          items: widget.ctrl.currencies.map((c) => DropdownMenuItem(value: c.code, child: Text(c.code))).toList(),
                          onChanged: (v) => setD(() => currency = v ?? 'YER'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: limitCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(labelText: widget.ctrl.s.t('الحد الائتماني', 'Credit Limit')),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: catCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('التصنيف', 'Category'))),
                  const SizedBox(height: 8),
                  TextField(controller: notesCtrl, decoration: InputDecoration(labelText: widget.ctrl.s.t('ملاحظات', 'Notes'))),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(widget.ctrl.s.cancel)),
            FilledButton(
              onPressed: () async {
                final name = nameCtrl.text.trim();
                if (name.isEmpty) return;
                final d = await AsmDatabase.instance.db;
                final now = AsmFormatters.isoNow();
                final data = {
                  'company_id': widget.ctrl.activeCompanyId,
                  'branch_id': widget.ctrl.activeBranchId,
                  'type': widget.partyType,
                  'code': existing?.code ?? '${widget.partyType == 'customer' ? 'C' : 'S'}-${DateTime.now().millisecondsSinceEpoch % 100000}',
                  'name': name,
                  'phone': phoneCtrl.text.trim(),
                  'whatsapp': waCtrl.text.trim().isEmpty ? phoneCtrl.text.trim() : waCtrl.text.trim(),
                  'address': addrCtrl.text.trim(),
                  'category': catCtrl.text.trim(),
                  'currency': currency,
                  'credit_limit': double.tryParse(limitCtrl.text.trim()) ?? 0,
                  'notes': notesCtrl.text.trim(),
                  'last_activity_at': now,
                };
                if (existing == null) {
                  data['balance'] = 0.0;
                  data['created_at'] = now;
                  final id = await d.insert('parties', data);
                  await AsmDatabase.instance.logAudit(
                    d,
                    companyId: widget.ctrl.activeCompanyId,
                    userName: widget.ctrl.activeUser?.name ?? 'User',
                    action: 'CREATE_${widget.partyType.toUpperCase()}',
                    entityType: 'party',
                    entityId: id,
                    newValue: name,
                  );
                } else {
                  await d.update('parties', data, where: 'id = ?', whereArgs: [existing.id]);
                }
                Navigator.pop(ctx, true);
              },
              child: Text(widget.ctrl.s.save),
            ),
          ],
        ),
      ),
    );
    nameCtrl.dispose();
    phoneCtrl.dispose();
    waCtrl.dispose();
    addrCtrl.dispose();
    limitCtrl.dispose();
    catCtrl.dispose();
    notesCtrl.dispose();
    if (saved == true) {
      await widget.ctrl.reloadAll();
      _load();
    }
  }

  Future<void> _showPartyDetails(PartyModel party) async {
    final d = await AsmDatabase.instance.db;
    final invs = await d.query(
      'invoices',
      where: 'party_id = ? AND is_deleted = 0',
      whereArgs: [party.id],
      orderBy: 'id DESC',
    );
    final vouchers = await d.query(
      'vouchers',
      where: 'party_id = ? AND is_deleted = 0',
      whereArgs: [party.id],
      orderBy: 'id DESC',
    );

    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        builder: (_, scroll) => Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            controller: scroll,
            children: [
              Row(
                children: [
                  CircleAvatar(radius: 26, child: Text(party.name.isNotEmpty ? party.name[0] : '?')),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(party.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                        Text('${party.code} • ${party.phone} • ${party.category}'),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(
                      AsmFormatters.money(party.balance, currency: party.currency, hide: widget.ctrl.hideBalances),
                      style: TextStyle(fontWeight: FontWeight.bold, color: party.balance > 0 ? Colors.red : Colors.green),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (party.phone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () => launchUrl(Uri.parse('tel:${party.phone}')),
                      icon: const Icon(Icons.call),
                      label: Text(widget.ctrl.s.t('اتصال', 'Call')),
                    ),
                  if (party.whatsapp.isNotEmpty || party.phone.isNotEmpty)
                    OutlinedButton.icon(
                      onPressed: () {
                        final msg = WhatsappService.renderTemplate(
                          templateBody: widget.ctrl.isAr
                              ? 'مرحباً {name}، رصيدكم الحالي هو {remaining} {currency}.'
                              : 'Hello {name}, your current balance is {remaining} {currency}.',
                          name: party.name,
                          remaining: party.balance,
                          currency: party.currency,
                        );
                        WhatsappService.sendWhatsAppMessage(
                          partyId: party.id,
                          partyName: party.name,
                          phone: party.whatsapp.isNotEmpty ? party.whatsapp : party.phone,
                          templateCode: 'debt_reminder',
                          messageText: msg,
                        );
                      },
                      icon: const Icon(Icons.chat, color: Colors.green),
                      label: const Text('WhatsApp'),
                    ),
                  OutlinedButton.icon(
                    onPressed: () {
                      final comp = widget.ctrl.activeCompany;
                      if (comp == null) return;
                      final rows = [
                        ...invs.map((i) => ['${i['created_at']}'.substring(0, 10), '${i['invoice_no']}', '${i['total']}', '${i['paid_amount']}']),
                        ...vouchers.map((v) => ['${v['created_at']}'.substring(0, 10), '${v['voucher_no']}', '0', '${v['amount']}']),
                      ];
                      PdfService.shareStatementPdf(
                        company: comp,
                        title: '${widget.ctrl.s.t('كشف حساب', 'Account Statement')}: ${party.name}',
                        headers: widget.ctrl.isAr ? ['التاريخ', 'المرجع', 'الإجمالي', 'المدفوع'] : ['Date', 'Ref', 'Total', 'Paid'],
                        rows: rows,
                        footerSummary: '${widget.ctrl.s.t('الرصيد الصافي', 'Net Balance')}: ${AsmFormatters.money(party.balance, currency: party.currency)}',
                        isAr: widget.ctrl.isAr,
                      );
                    },
                    icon: const Icon(Icons.picture_as_pdf),
                    label: Text(widget.ctrl.s.t('كشف حساب PDF', 'Statement PDF')),
                  ),
                ],
              ),
              const Divider(height: 24),
              Text(widget.ctrl.s.t('الفواتير (${invs.length})', 'Invoices (${invs.length})'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ...invs.map((i) => ListTile(
                    dense: true,
                    title: Text('${i['invoice_no']} (${i['type']})'),
                    subtitle: Text('${i['created_at']}'.substring(0, 10)),
                    trailing: Text('${i['total']} ${i['currency']}'),
                  )),
              const Divider(),
              Text(widget.ctrl.s.t('السندات (${vouchers.length})', 'Vouchers (${vouchers.length})'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ...vouchers.map((v) => ListTile(
                    dense: true,
                    title: Text('${v['voucher_no']} (${v['type']})'),
                    subtitle: Text('${v['created_at']}'.substring(0, 10)),
                    trailing: Text('${v['amount']} ${v['currency']}'),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    final isCust = widget.partyType == 'customer';

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addOrEditParty(),
        icon: const Icon(Icons.add),
        label: Text(isCust ? s.t('إضافة عميل', 'Add Customer') : s.t('إضافة مورد', 'Add Supplier')),
      ),
      body: Column(
        children: [
          TabBar(
            controller: _tabCtrl,
            tabs: [
              Tab(text: isCust ? s.t('العملاء', 'Customers') : s.t('الموردون', 'Suppliers')),
              Tab(text: s.t('أعمار الديون', 'Debt Aging')),
              Tab(text: s.t('الأقساط (${_installments.length})', 'Installments')),
            ],
          ),
          Expanded(
            child: TabBarView(
              controller: _tabCtrl,
              children: [
                _buildListTab(context),
                _buildAgingTab(context),
                _buildInstallmentsTab(context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListTab(BuildContext context) {
    final s = widget.ctrl.s;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _searchCtrl,
            onChanged: (_) => _load(),
            decoration: InputDecoration(
              hintText: s.t('ابحث بالاسم أو الهاتف أو الكود...', 'Search name, phone or code...'),
              prefixIcon: const Icon(Icons.search),
            ),
          ),
        ),
        Expanded(
          child: _parties.isEmpty
              ? Center(child: Text(s.noData))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 80),
                  itemCount: _parties.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (_, i) {
                    final p = _parties[i];
                    final overLimit = p.creditLimit > 0 && p.balance > p.creditLimit;
                    return Card(
                      child: ListTile(
                        onTap: () => _showPartyDetails(p),
                        leading: CircleAvatar(child: Text(p.name.isNotEmpty ? p.name[0] : '?')),
                        title: Row(
                          children: [
                            Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold))),
                            if (overLimit) const Icon(Icons.warning, color: Colors.red, size: 18),
                          ],
                        ),
                        subtitle: Text('${p.phone} • ${p.category} ${p.loyaltyPoints > 0 ? "• ★ ${p.loyaltyPoints}" : ""}'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AsmFormatters.money(p.balance, currency: p.currency, hide: widget.ctrl.hideBalances),
                              style: TextStyle(fontWeight: FontWeight.bold, color: p.balance > 0 ? Colors.red : Colors.green),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => _addOrEditParty(p),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _buildAgingTab(BuildContext context) {
    final s = widget.ctrl.s;
    return FutureBuilder<List<Map<String, Object?>>>(
      future: AsmDatabase.instance.db.then((d) => d.query(
            'invoices',
            where: "company_id = ? AND is_deleted = 0 AND remaining_amount > 0 AND type = ?",
            whereArgs: [widget.ctrl.activeCompanyId, widget.partyType == 'customer' ? 'sale' : 'purchase'],
          )),
      builder: (_, snap) {
        final rows = snap.data ?? [];
        double b0 = 0, b31 = 0, b61 = 0, b90 = 0;
        final now = DateTime.now();
        for (final r in rows) {
          final rem = (r['remaining_amount'] as num).toDouble();
          final dt = AsmFormatters.parseDate(r['created_at'] as String?);
          final age = now.difference(dt).inDays;
          if (age <= 30) {
            b0 += rem;
          } else if (age <= 60) {
            b31 += rem;
          } else if (age <= 90) {
            b61 += rem;
          } else {
            b90 += rem;
          }
        }
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(child: ListTile(title: Text(s.t('0 – 30 يوماً', '0 - 30 Days')), trailing: Text(AsmFormatters.money(b0, currency: widget.ctrl.activeCurrency)))),
            const SizedBox(height: 8),
            Card(child: ListTile(title: Text(s.t('31 – 60 يوماً', '31 - 60 Days')), trailing: Text(AsmFormatters.money(b31, currency: widget.ctrl.activeCurrency)))),
            const SizedBox(height: 8),
            Card(child: ListTile(title: Text(s.t('61 – 90 يوماً', '61 - 90 Days')), trailing: Text(AsmFormatters.money(b61, currency: widget.ctrl.activeCurrency)))),
            const SizedBox(height: 8),
            Card(child: ListTile(title: Text(s.t('أكثر من 90 يوماً (حرج)', 'Over 90 Days (Critical)')), trailing: Text(AsmFormatters.money(b90, currency: widget.ctrl.activeCurrency), style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold)))),
          ],
        );
      },
    );
  }

  Widget _buildInstallmentsTab(BuildContext context) {
    final s = widget.ctrl.s;
    if (_installments.isEmpty) return Center(child: Text(s.noData));
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: _installments.length,
      itemBuilder: (_, i) {
        final ins = _installments[i];
        final rem = ((ins['amount'] as num).toDouble() - (ins['paid_amount'] as num).toDouble());
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text('${ins['party_name']} — ${s.t('قسط', 'Inst')} #${ins['installment_no']}'),
            subtitle: Text('${s.t('الاستحقاق', 'Due')}: ${ins['due_date']}'),
            trailing: Text(AsmFormatters.money(rem, currency: widget.ctrl.activeCurrency), style: const TextStyle(fontWeight: FontWeight.bold)),
          ),
        );
      },
    );
  }
}
