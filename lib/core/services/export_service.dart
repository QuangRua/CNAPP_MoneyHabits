import 'dart:convert';
import 'dart:io';

import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../models/transaction_model.dart';
import '../config/app_constants.dart';
import '../utils/format_utils.dart';

/// Dịch vụ xuất dữ liệu PDF, Excel, CSV
class ExportService {
  ExportService._();
  static final ExportService instance = ExportService._();

  Future<File> exportToCsv(List<TransactionWithDetails> transactions) async {
    final buffer = StringBuffer();
    buffer.writeln('Ngày,Loại,Danh mục,Ví,Số tiền,Ghi chú');

    for (final item in transactions) {
      final t = item.transaction;
      buffer.writeln([
        FormatUtils.formatDate(t.date),
        t.type.label,
        item.categoryName ?? '',
        item.walletName ?? '',
        t.amount.toString(),
        t.note ?? '',
      ].map(_escapeCsv).join(','));
    }

    return _writeFile('transactions.csv', buffer.toString());
  }

  Future<File> exportToExcel(List<TransactionWithDetails> transactions) async {
    final excel = Excel.createExcel();
    final sheet = excel['Giao dịch'];
    excel.delete('Sheet1');

    sheet.appendRow([
      TextCellValue('Ngày'),
      TextCellValue('Loại'),
      TextCellValue('Danh mục'),
      TextCellValue('Ví'),
      TextCellValue('Số tiền'),
      TextCellValue('Ghi chú'),
    ]);

    for (final item in transactions) {
      final t = item.transaction;
      sheet.appendRow([
        TextCellValue(FormatUtils.formatDate(t.date)),
        TextCellValue(t.type.label),
        TextCellValue(item.categoryName ?? ''),
        TextCellValue(item.walletName ?? ''),
        DoubleCellValue(t.amount),
        TextCellValue(t.note ?? ''),
      ]);
    }

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/transactions.xlsx');
    await file.writeAsBytes(excel.encode()!);
    return file;
  }

  Future<File> exportToPdf({
    required List<TransactionWithDetails> transactions,
    required double totalIncome,
    required double totalExpense,
    required String periodLabel,
  }) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              'Báo cáo ${AppConstants.appName} - $periodLabel',
              style: pw.TextStyle(
                fontSize: 20,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Tổng thu: ${FormatUtils.formatCurrency(totalIncome)}'),
              pw.Text('Tổng chi: ${FormatUtils.formatCurrency(totalExpense)}'),
              pw.Text(
                'Số dư: ${FormatUtils.formatCurrency(totalIncome - totalExpense)}',
              ),
            ],
          ),
          pw.SizedBox(height: 20),
          pw.TableHelper.fromTextArray(
            headers: ['Ngày', 'Loại', 'Danh mục', 'Số tiền'],
            data: transactions.map((item) {
              final t = item.transaction;
              return [
                FormatUtils.formatDate(t.date),
                t.type.label,
                item.categoryName ?? '',
                FormatUtils.formatCurrency(t.amount),
              ];
            }).toList(),
          ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/report.pdf');
    await file.writeAsBytes(await pdf.save());
    return file;
  }

  Future<void> shareFile(File file) async {
    await Share.shareXFiles([XFile(file.path)]);
  }

  String _escapeCsv(String value) {
    if (value.contains(',') || value.contains('"') || value.contains('\n')) {
      return '"${value.replaceAll('"', '""')}"';
    }
    return value;
  }

  Future<File> _writeFile(String name, String content) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name');
    await file.writeAsString(content, encoding: utf8);
    return file;
  }
}
