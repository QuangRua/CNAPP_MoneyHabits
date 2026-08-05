import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../models/transaction_model.dart';
import '../../repositories/transaction_repository.dart';

/// Persists a quick transaction and its receipt as one application operation.
class QuickTransactionService {
  QuickTransactionService(this._transactionRepository);

  final TransactionRepository _transactionRepository;
  static const _uuid = Uuid();

  Future<TransactionModel> create({
    required TransactionModel transaction,
    String? sourcePhotoPath,
  }) async {
    if (!transaction.amount.isFinite || transaction.amount <= 0) {
      throw const FormatException('Số tiền phải lớn hơn 0.');
    }
    if (transaction.userId.isEmpty ||
        transaction.walletId.isEmpty ||
        transaction.categoryId.isEmpty) {
      throw const FormatException('Thông tin giao dịch chưa đầy đủ.');
    }

    final created = await _transactionRepository.create(
      transaction.copyWith(photoPath: sourcePhotoPath),
    );
    if (sourcePhotoPath != null && sourcePhotoPath.trim().isNotEmpty) {
      unawaited(_persistAndAttachReceipt(created.id, sourcePhotoPath));
    }
    return created;
  }

  Future<void> _persistAndAttachReceipt(
    String transactionId,
    String sourcePhotoPath,
  ) async {
    String? savedPhotoPath;
    try {
      savedPhotoPath = await _persistReceipt(sourcePhotoPath);
      if (savedPhotoPath == null) return;
      await _transactionRepository.updatePhotoPath(
        transactionId: transactionId,
        photoPath: savedPhotoPath,
      );
    } catch (_) {
      if (savedPhotoPath != null) {
        final orphan = File(savedPhotoPath);
        if (await orphan.exists()) await orphan.delete();
      }
      // The transaction keeps the temporary source path if persistence fails.
    }
  }

  Future<String?> _persistReceipt(String? sourcePhotoPath) async {
    if (sourcePhotoPath == null || sourcePhotoPath.trim().isEmpty) return null;

    final source = File(sourcePhotoPath);
    if (!await source.exists()) {
      throw const FileSystemException('Không tìm thấy ảnh hóa đơn.');
    }

    final appDirectory = await getApplicationDocumentsDirectory();
    final receiptDirectory = Directory(p.join(appDirectory.path, 'receipts'));
    if (!await receiptDirectory.exists()) {
      await receiptDirectory.create(recursive: true);
    }

    final extension = p.extension(source.path).isEmpty
        ? '.jpg'
        : p.extension(source.path).toLowerCase();
    final destination = p.join(
      receiptDirectory.path,
      'receipt_${DateTime.now().millisecondsSinceEpoch}_${_uuid.v4()}$extension',
    );
    return (await source.copy(destination)).path;
  }
}
