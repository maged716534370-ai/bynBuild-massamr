import 'package:flutter/material.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';
import '../services/ai_service.dart';
import '../services/pdf_service.dart';
import '../services/whatsapp_service.dart';
import '../state/asm_controller.dart';

class ReportsScreen extends StatefulWidget {
  final AsmController ctrl;
  const ReportsScreen({super.key, required this.ctrl});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  double _priceDeltaPct = 0;
  double _expenseDeltaPct = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    final sum = widget.ctrl.summary;
    final cur = widget.ctrl.activeCurrency;

    final simSales = sum.totalSales * (1 + _priceDeltaPct / 100);
    final simExp = sum.totalExpenses * (1 + _expenseDeltaPct / 100);
    final simProfit = sum.realProfit + (simSales - sum.totalSales) - (simExp - sum.totalExpenses);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(s.t('مركز التقارير الموحد وذكاء الأعمال', 'Unified Report Center & BI'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: () async {
                final comp = widget.ctrl.activeCompany;
                if (comp == null) return;
                final invs = await AsmDatabase.instance.getInvoices(widget.ctrl.activeCompanyId, type: 'sale');
                await PdfService.shareStatementPdf(
                  company: comp,
                  title: s.t('تقرير المبيعات التفصيلي', 'Sales Report'),
                  headers: widget.ctrl.isAr ? ['التاريخ', 'الرقم', 'العميل', 'الإجمالي', 'الربح'] : ['Date', 'No', 'Customer', 'Total', 'Profit'],
                  rows: invs.map((i) => [i.createdAt.substring(0, 10), i.invoiceNo, i.partyName, '${i.total}', '${i.profit}']).toList(),
                  footerSummary: '${s.t('إجمالي المبيعات', 'Total Sales')}: ${AsmFormatters.money(sum.totalSales, currency: cur)}',
                  isAr: widget.ctrl.isAr,
                );
              },
              icon: const Icon(Icons.picture_as_pdf),
              label: Text(s.t('تصدير تقرير المبيعات PDF', 'Sales PDF')),
            ),
            FilledButton.icon(
              onPressed: () async {
                final comp = widget.ctrl.activeCompany;
                if (comp == null) return;
                final prods = await AsmDatabase.instance.getProducts(widget.ctrl.activeCompanyId);
                await PdfService.shareStatementPdf(
                  company: comp,
                  title: s.t('تقرير تقييم المخزون', 'Inventory Valuation Report'),
                  headers: widget.ctrl.isAr ? ['SKU', 'الصنف', 'الكمية', 'التكلفة', 'القيمة'] : ['SKU', 'Item', 'Qty', 'Cost', 'Value'],
                  rows: prods.map((p) => [p.sku, p.name, '${p.totalStock}', '${p.costPrice}', '${p.totalStock * p.costPrice}']).toList(),
                  footerSummary: '${s.t('إجمالي قيمة المخزون', 'Total Value')}: ${AsmFormatters.money(sum.inventoryValue, currency: cur)}',
                  isAr: widget.ctrl.isAr,
                );
              },
              icon: const Icon(Icons.inventory),
              label: Text(s.t('تقرير المخزون PDF', 'Inventory PDF')),
            ),
            FilledButton.icon(
              onPressed: () async {
                final comp = widget.ctrl.activeCompany;
                if (comp == null) return;
                final clients = await AsmDatabase.instance.getParties(widget.ctrl.activeCompanyId, 'customer');
                await PdfService.shareStatementPdf(
                  company: comp,
                  title: s.t('تقرير ديون العملاء', 'Receivables Report'),
                  headers: widget.ctrl.isAr ? ['العميل', 'الهاتف', 'الرصيد', 'العملة'] : ['Customer', 'Phone', 'Balance', 'Cur'],
                  rows: clients.where((c) => c.balance != 0).map((c) => [c.name, c.phone, '${c.balance}', c.currency]).toList(),
                  footerSummary: '${s.t('إجمالي المستحقات', 'Total Receivables')}: ${AsmFormatters.money(sum.receivables, currency: cur)}',
                  isAr: widget.ctrl.isAr,
                );
              },
              icon: const Icon(Icons.request_quote),
              label: Text(s.t('تقرير الديون PDF', 'Debts PDF')),
            ),
          ],
        ),
        const SizedBox(height: 18),

        // What-If Business Simulator
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.t('محاكي "ماذا سيحدث لو؟"', 'What-If Business Simulator'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('${s.t('تغيير أسعار البيع', 'Price Change')}: ${_priceDeltaPct.toStringAsFixed(0)}%'),
                Slider(
                  value: _priceDeltaPct,
                  min: -30,
                  max: 50,
                  divisions: 16,
                  label: '${_priceDeltaPct.toStringAsFixed(0)}%',
                  onChanged: (v) => setState(() => _priceDeltaPct = v),
                ),
                Text('${s.t('تغيير المصروفات', 'Expense Change')}: ${_expenseDeltaPct.toStringAsFixed(0)}%'),
                Slider(
                  value: _expenseDeltaPct,
                  min: -30,
                  max: 50,
                  divisions: 16,
                  label: '${_expenseDeltaPct.toStringAsFixed(0)}%',
                  onChanged: (v) => setState(() => _expenseDeltaPct = v),
                ),
                const Divider(),
                ListTile(
                  dense: true,
                  title: Text(s.t('المبيعات المتوقعة', 'Projected Sales')),
                  trailing: Text(AsmFormatters.money(simSales, currency: cur), style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                ListTile(
                  dense: true,
                  title: Text(s.t('الربح الصافي المتوقع', 'Projected Net Profit')),
                  trailing: Text(
                    AsmFormatters.money(simProfit, currency: cur),
                    style: TextStyle(fontWeight: FontWeight.bold, color: simProfit >= 0 ? Colors.green : Colors.red),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class AsmAiScreen extends StatefulWidget {
  final AsmController ctrl;
  const AsmAiScreen({super.key, required this.ctrl});

  @override
  State<AsmAiScreen> createState() => _AsmAiScreenState();
}

class _AsmAiScreenState extends State<AsmAiScreen> {
  final _inputCtrl = TextEditingController();
  final List<({bool isUser, String text, AiActionProposal? proposal})> _messages = [];
  bool _busy = false;

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty) return;
    if (preset == null) _inputCtrl.clear();

    setState(() {
      _messages.add((isUser: true, text: text, proposal: null));
      _busy = true;
    });

    final resp = await AsmAiService.answerQuery(
      companyId: widget.ctrl.activeCompanyId,
      currency: widget.ctrl.activeCurrency,
      query: text,
      isAr: widget.ctrl.isAr,
    );

    if (mounted) {
      setState(() {
        _messages.add((isUser: false, text: resp.text, proposal: resp.proposal));
        _busy = false;
      });
    }
  }

  Future<void> _confirmProposal(AiActionProposal p) async {
    final d = await AsmDatabase.instance.db;
    final cash = await d.query('cash_accounts', where: 'company_id = ?', whereArgs: [widget.ctrl.activeCompanyId], limit: 1);
    if (cash.isEmpty) return;
    final cashId = (cash.first['id'] as num).toInt();

    if (p.actionType == 'expense' || p.actionType == 'receipt') {
      await AsmDatabase.instance.postVoucher(
        companyId: widget.ctrl.activeCompanyId,
        branchId: widget.ctrl.activeBranchId,
        type: p.actionType,
        partyId: p.partyId,
        partyName: p.partyOrCategory,
        cashAccountId: cashId,
        category: p.actionType == 'expense' ? p.partyOrCategory : '',
        currency: p.currency,
        exchangeRate: 1,
        amount: p.amount,
        userName: '${widget.ctrl.activeUser?.name ?? 'User'} (ASM AI)',
        notes: p.description,
      );
    } else if (p.actionType == 'customer_debt' && p.partyId != null) {
      await d.rawUpdate('UPDATE parties SET balance = balance + ? WHERE id = ?', [p.amount, p.partyId]);
      await AsmDatabase.instance.logAudit(
        d,
        companyId: widget.ctrl.activeCompanyId,
        userName: '${widget.ctrl.activeUser?.name ?? 'User'} (ASM AI)',
        action: 'AI_CONFIRMED_DEBT',
        entityType: 'party',
        entityId: p.partyId,
        oldValue: '${p.previousBalance}',
        newValue: '${p.newBalance}',
        reason: p.description,
      );
    }

    await widget.ctrl.reloadAll();
    if (mounted) {
      setState(() {
        _messages.add((
          isUser: false,
          text: widget.ctrl.s.t('✅ تم تنفيذ العملية واعتمادها في السجل المحاسبي.', '✅ Operation posted to ledger.'),
          proposal: null,
        ));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.ctrl.s;
    final suggestions = widget.ctrl.isAr
        ? ['كيف وضع الشركة؟', 'من أكثر عميل عليه دين؟', 'ما المنتجات التي ستنفد؟', 'ما أكثر منتج ربحاً؟', 'راجع الحسابات']
        : ['Business health?', 'Top debtors?', 'Low stock?', 'Top profit?', 'Audit errors'];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: suggestions
                  .map((q) => Padding(
                        padding: const EdgeInsets.only(end: 8),
                        child: ActionChip(label: Text(q), onPressed: () => _send(q)),
                      ))
                  .toList(),
            ),
          ),
        ),
        Expanded(
          child: _messages.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      s.t(
                        'مساعد ASM AI التنفيذي (يعمل Offline على بياناتك الحقيقية)\nاسأل أي سؤال مالي أو اكتب أمراً مثل: "صرف 5000 إيجار"',
                        'ASM AI Executive Copilot (100% Offline over live SQLite data)',
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: _messages.length,
                  itemBuilder: (_, i) {
                    final m = _messages[i];
                    return Align(
                      alignment: m.isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 520),
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: m.isUser
                              ? Theme.of(context).colorScheme.primaryContainer
                              : Theme.of(context).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(m.text),
                            if (m.proposal != null) ...[
                              const Divider(),
                              Text('${s.t('البيان', 'Action')}: ${m.proposal!.description}', style: const TextStyle(fontWeight: FontWeight.bold)),
                              Text('${s.t('الطرف/البند', 'Target')}: ${m.proposal!.partyOrCategory}'),
                              Text('${s.t('المبلغ', 'Amount')}: ${AsmFormatters.money(m.proposal!.amount, currency: m.proposal!.currency)}'),
                              Text('${s.t('الحساب المقابل', 'Contra')}: ${m.proposal!.contraAccount}'),
                              if (m.proposal!.partyId != null)
                                Text('${s.t('الرصيد السابق -> الجديد', 'Prev -> New')}: ${AsmFormatters.number(m.proposal!.previousBalance)} -> ${AsmFormatters.number(m.proposal!.newBalance)}'),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  FilledButton.icon(
                                    onPressed: () => _confirmProposal(m.proposal!),
                                    icon: const Icon(Icons.check, size: 18),
                                    label: Text(s.t('تأكيد العملية', 'Confirm')),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: () => setState(() => _messages.removeAt(i)),
                                    child: Text(s.cancel),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_busy) const LinearProgressIndicator(),
        Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _inputCtrl,
                  onSubmitted: (_) => _send(),
                  decoration: InputDecoration(
                    hintText: s.t('اسأل ASM AI أو اكتب أمراً محاسبياً...', 'Ask ASM AI or type a command...'),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(onPressed: () => _send(), child: const Icon(Icons.send)),
            ],
          ),
        ),
      ],
    );
  }
}

class WhatsappCenterScreen extends StatefulWidget {
  final AsmController ctrl;
  const WhatsappCenterScreen({super.key, required this.ctrl});

  @override
  State<WhatsappCenterScreen> createState() => _WhatsappCenterScreenState();
}

class _WhatsappCenterScreenState extends State<WhatsappCenterScreen> {
  List<PartyModel> _customers = [];
  List<Map<String, Object?>> _templates = [];
  List<Map<String, Object?>> _logs = [];
  int? _partyId;
  String _templateCode = 'debt_reminder';
  final _msgCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final d = await AsmDatabase.instance.db;
    final custs = await AsmDatabase.instance.getParties(widget.ctrl.activeCompanyId, 'customer');
    final tmpls = await d.query('whatsapp_templates');
    final logs = await d.query('whatsapp_logs', orderBy: 'id DESC', limit: 30);

    if (mounted) {
      setState(() {
        _customers = custs;
        _templates = tmpls;
        _logs = logs;
        _partyId ??= custs.isNotEmpty ? custs.first.id : null;
      });
      _renderMsg();
    }
  }

  void _renderMsg() {
    final party = asmFirstOrNull(_customers, (c) => c.id == _partyId);
    final tmpl = asmFirstOrNull(_templates, (t) => t['code'] == _templateCode);
    if (party == null || tmpl == null) return;
    final body = widget.ctrl.isAr ? (tmpl['body_ar'] as String) : (tmpl['body_en'] as String);
    _msgCtrl.text = WhatsappService.renderTemplate(
      templateBody: body,
      name: party.name,
      amount: party.balance,
      remaining: party.balance,
      currency: party.currency,
    );
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    super.dispose();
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
                Text(s.t('مركز إرسال رسائل WhatsApp', 'WhatsApp Messaging Center'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  value: _customers.any((c) => c.id == _partyId) ? _partyId : null,
                  decoration: InputDecoration(labelText: s.t('اختر العميل', 'Select Customer')),
                  items: _customers.map((c) => DropdownMenuItem(value: c.id, child: Text('${c.name} (${c.whatsapp.isEmpty ? c.phone : c.whatsapp})'))).toList(),
                  onChanged: (v) {
                    setState(() => _partyId = v);
                    _renderMsg();
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: _templates.any((t) => t['code'] == _templateCode) ? _templateCode : null,
                  decoration: InputDecoration(labelText: s.t('قالب الرسالة', 'Template')),
                  items: _templates.map((t) => DropdownMenuItem(value: t['code'] as String, child: Text('${widget.ctrl.isAr ? t['title_ar'] : t['title_en']}'))).toList(),
                  onChanged: (v) {
                    setState(() => _templateCode = v ?? 'debt_reminder');
                    _renderMsg();
                  },
                ),
                const SizedBox(height: 10),
                TextField(controller: _msgCtrl, maxLines: 4, decoration: InputDecoration(labelText: s.t('نص الرسالة', 'Message Text'))),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () async {
                    final party = asmFirstOrNull(_customers, (c) => c.id == _partyId);
                    if (party == null) return;
                    final ok = await WhatsappService.sendWhatsAppMessage(
                      partyId: party.id,
                      partyName: party.name,
                      phone: party.whatsapp.isNotEmpty ? party.whatsapp : party.phone,
                      templateCode: _templateCode,
                      messageText: _msgCtrl.text.trim(),
                    );
                    _load();
                    if (mounted && !ok) {
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s.t('رقم الهاتف غير متوفر أو تعذر فتح WhatsApp', 'Missing phone or WhatsApp unavailable'))));
                    }
                  },
                  icon: const Icon(Icons.send),
                  label: Text(s.t('إرسال عبر WhatsApp', 'Send via WhatsApp')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(s.t('سجل الرسائل', 'Sent Log'), style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (_logs.isEmpty)
          Card(child: Padding(padding: const EdgeInsets.all(20), child: Center(child: Text(s.noData))))
        else
          ..._logs.map((l) => Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text('${l['party_name']} (${l['phone']})'),
                  subtitle: Text('${l['message_text']}'),
                  trailing: Chip(label: Text('${l['status']}')),
                ),
              )),
      ],
    );
  }
}
