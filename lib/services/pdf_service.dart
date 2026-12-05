import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../core/utils/formatters.dart';
import '../data/asm_database.dart';
import '../data/models/asm_models.dart';

class PdfService {
  static Future<pw.Font> _loadArabicSafeFont() async {
    const systemCandidates = [
      '/system/fonts/NotoNaskhArabic-Regular.ttf',
      '/system/fonts/NotoSansArabic-Regular.ttf',
      '/system/fonts/DroidSansArabic.ttf',
      '/system/fonts/Roboto-Regular.ttf',
    ];
    for (final path in systemCandidates) {
      try {
        final f = File(path);
        if (await f.exists()) {
          final bytes = await f.readAsBytes();
          return pw.Font.ttf(ByteData.sublistView(bytes));
        }
      } catch (_) {}
    }
    try {
      return await PdfGoogleFonts.cairoRegular().timeout(const Duration(seconds: 3));
    } catch (_) {
      return pw.Font.helvetica();
    }
  }

  static Future<void> printOrShareInvoice({
    required CompanyModel company,
    required InvoiceModel invoice,
    required List<Map<String, Object?>> items,
    required bool isAr,
  }) async {
    final font = await _loadArabicSafeFont();
    final doc = pw.Document();
    final dir = isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        textDirection: dir,
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: [
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(company.name, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                    if (company.phone.isNotEmpty) pw.Text(company.phone),
                    if (company.address.isNotEmpty) pw.Text(company.address),
                    if (company.taxNumber.isNotEmpty) pw.Text('VAT: ${company.taxNumber}'),
                  ],
                ),
                pw.BarcodeWidget(
                  barcode: pw.Barcode.qrCode(),
                  data: 'ASM|${company.name}|${invoice.invoiceNo}|${invoice.total}|${invoice.createdAt}',
                  width: 68,
                  height: 68,
                ),
              ],
            ),
            pw.Divider(),
            pw.SizedBox(height: 8),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('${isAr ? 'رقم الفاتورة' : 'Invoice #'}: ${invoice.invoiceNo}'),
                pw.Text('${isAr ? 'التاريخ' : 'Date'}: ${invoice.createdAt.substring(0, 10)}'),
              ],
            ),
            pw.Text('${isAr ? 'الطرف' : 'Party'}: ${invoice.partyName}'),
            pw.SizedBox(height: 12),
            pw.TableHelper.fromTextArray(
              headers: isAr
                  ? ['الصنف', 'الوحدة', 'الكمية', 'السعر', 'الخصم', 'الإجمالي']
                  : ['Item', 'Unit', 'Qty', 'Price', 'Disc', 'Total'],
              data: items.map((it) => [
                '${it['product_name']}',
                '${it['unit_label']}',
                AsmFormatters.number(((it['quantity'] as num?) ?? 0).toDouble()),
                AsmFormatters.number(((it['unit_price'] as num?) ?? 0).toDouble()),
                AsmFormatters.number(((it['discount'] as num?) ?? 0).toDouble()),
                AsmFormatters.number(((it['line_total'] as num?) ?? 0).toDouble()),
              ]).toList(),
            ),
            pw.SizedBox(height: 14),
            pw.Align(
              alignment: pw.Alignment.centerLeft,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text('${isAr ? 'المجموع الفرعي' : 'Subtotal'}: ${AsmFormatters.money(invoice.subtotal, currency: invoice.currency)}'),
                  pw.Text('${isAr ? 'الخصم' : 'Discount'}: ${AsmFormatters.money(invoice.discount, currency: invoice.currency)}'),
                  pw.Text('${isAr ? 'الضريبة' : 'Tax'}: ${AsmFormatters.money(invoice.taxAmount, currency: invoice.currency)}'),
                  pw.Text('${isAr ? 'الإجمالي' : 'Total'}: ${AsmFormatters.money(invoice.total, currency: invoice.currency)}',
                      style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  pw.Text('${isAr ? 'المدفوع' : 'Paid'}: ${AsmFormatters.money(invoice.paidAmount, currency: invoice.currency)}'),
                  pw.Text('${isAr ? 'المتبقي' : 'Remaining'}: ${AsmFormatters.money(invoice.remainingAmount, currency: invoice.currency)}'),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: '${invoice.invoiceNo}.pdf',
    );
  }

  static Future<void> shareStatementPdf({
    required CompanyModel company,
    required String title,
    required List<String> headers,
    required List<List<String>> rows,
    required String footerSummary,
    required bool isAr,
  }) async {
    final font = await _loadArabicSafeFont();
    final doc = pw.Document();
    final dir = isAr ? pw.TextDirection.rtl : pw.TextDirection.ltr;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        textDirection: dir,
        build: (context) => [
          pw.Text(company.name, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          pw.Text(title, style: pw.TextStyle(fontSize: 14)),
          pw.Text('${isAr ? 'تاريخ التصدير' : 'Exported'}: ${AsmFormatters.dateTime(DateTime.now())}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(headers: headers, data: rows),
          pw.SizedBox(height: 12),
          pw.Text(footerSummary, style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );

    await Printing.sharePdf(
      bytes: await doc.save(),
      filename: 'asm_report_${DateTime.now().millisecondsSinceEpoch}.pdf',
    );
  }

  static Future<void> printInvoiceById(int invoiceId, CompanyModel company, bool isAr) async {
    final d = await AsmDatabase.instance.db;
    final invRows = await d.query('invoices', where: 'id = ?', whereArgs: [invoiceId]);
    if (invRows.isEmpty) return;
    final items = await d.query('invoice_items', where: 'invoice_id = ?', whereArgs: [invoiceId]);
    await printOrShareInvoice(
      company: company,
      invoice: InvoiceModel.fromMap(invRows.first),
      items: items,
      isAr: isAr,
    );
  }
}
