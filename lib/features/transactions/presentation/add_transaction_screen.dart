import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../../../core/config/app_constants.dart';
import '../../../core/providers/repository_providers.dart';
import '../../../core/utils/money_input_formatter.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../models/wallet_model.dart';
import '../../auth/providers/auth_provider.dart';
import '../../dashboard/providers/app_data_providers.dart';
import 'camera_capture_screen.dart';

/// Màn hình thêm/sửa giao dịch
class AddTransactionScreen extends ConsumerStatefulWidget {
  const AddTransactionScreen({super.key, this.transaction});

  final TransactionModel? transaction;

  @override
  ConsumerState<AddTransactionScreen> createState() =>
      _AddTransactionScreenState();
}

class _AddTransactionScreenState extends ConsumerState<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final _imagePicker = ImagePicker();

  TransactionType _type = TransactionType.expense;
  String? _categoryId;
  String? _walletId;
  DateTime _date = DateTime.now();
  String? _photoPath;
  bool _loading = false;
  bool _photoSaved = false;
  String? _newPhotoPath;

  bool get _isEditing => widget.transaction != null;

  @override
  void initState() {
    super.initState();
    if (_isEditing) {
      final t = widget.transaction!;
      _type = t.type;
      _categoryId = t.categoryId;
      _walletId = t.walletId;
      _date = t.date;
      _amountController.text = formatVietnameseMoneyInput(t.amount);
      _noteController.text = t.note ?? '';
      _photoPath = t.photoPath;
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      if (!kIsWeb && source == ImageSource.camera) {
        final permission = await Permission.camera.request();
        if (!permission.isGranted) {
          if (mounted) {
            await _showPermissionHelp(permission.isPermanentlyDenied);
          }
          return;
        }
      }

      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1800,
      );
      if (picked == null) return;

      var savedPath = picked.path;
      if (kIsWeb) {
        final bytes = await picked.readAsBytes();
        final mimeType = picked.mimeType ?? 'image/jpeg';
        savedPath = 'data:$mimeType;base64,${base64Encode(bytes)}';
      } else {
        final appDirectory = await getApplicationDocumentsDirectory();
        final receiptDirectory =
            Directory(p.join(appDirectory.path, 'receipts'));
        if (!await receiptDirectory.exists()) {
          await receiptDirectory.create(recursive: true);
        }
        final extension = p.extension(picked.path).isEmpty
            ? '.jpg'
            : p.extension(picked.path);
        final destination = p.join(
          receiptDirectory.path,
          'receipt_${DateTime.now().millisecondsSinceEpoch}$extension',
        );
        savedPath = (await File(picked.path).copy(destination)).path;
      }
      await _deleteLocalPhoto(_newPhotoPath);
      if (mounted) {
        setState(() {
          _photoPath = savedPath;
          _newPhotoPath = kIsWeb ? null : savedPath;
        });
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không thể mở camera/ảnh: $error')),
        );
      }
    }
  }

  Future<void> _capturePhoto() async {
    if (!kIsWeb) {
      final permission = await Permission.camera.request();
      if (!permission.isGranted) {
        if (mounted) {
          await _showPermissionHelp(permission.isPermanentlyDenied);
        }
        return;
      }
    }

    if (!mounted) return;
    final capturedPath = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const CameraCaptureScreen()),
    );
    if (capturedPath == null || !mounted) return;

    var savedPath = capturedPath;
    if (!kIsWeb) {
      final appDirectory = await getApplicationDocumentsDirectory();
      final receiptDirectory = Directory(p.join(appDirectory.path, 'receipts'));
      if (!await receiptDirectory.exists()) {
        await receiptDirectory.create(recursive: true);
      }
      final destination = p.join(receiptDirectory.path,
          'receipt_${DateTime.now().millisecondsSinceEpoch}.jpg');
      savedPath = (await File(capturedPath).copy(destination)).path;
    }

    await _deleteLocalPhoto(_newPhotoPath);
    if (mounted) {
      setState(() {
        _photoPath = savedPath;
        _newPhotoPath = kIsWeb ? null : savedPath;
      });
    }
  }

  Future<void> _showPermissionHelp(bool permanentlyDenied) async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cần quyền camera'),
        content: Text(permanentlyDenied
            ? 'Bạn đã tắt quyền camera. Hãy bật lại trong Cài đặt để chụp hóa đơn.'
            : 'Cho phép truy cập camera để chụp và lưu ảnh hóa đơn.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Để sau'),
          ),
          if (permanentlyDenied)
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                openAppSettings();
              },
              child: const Text('Mở Cài đặt'),
            ),
        ],
      ),
    );
  }

  Future<void> _deleteLocalPhoto(String? path) async {
    if (kIsWeb || path == null || path.isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {
      // Ảnh không còn tồn tại cũng không làm gián đoạn việc lưu giao dịch.
    }
  }

  Future<void> _removePhoto() async {
    await _deleteLocalPhoto(_newPhotoPath);
    if (mounted) {
      setState(() {
        _photoPath = null;
        _newPhotoPath = null;
      });
    }
  }

  void _showPhotoSource() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('Thêm ảnh hóa đơn',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: _PhotoSourceButton(
                  icon: Icons.camera_alt_rounded,
                  label: 'Chụp ảnh',
                  onTap: () {
                    Navigator.pop(context);
                    _capturePhoto();
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _PhotoSourceButton(
                  icon: Icons.photo_library_rounded,
                  label: 'Thư viện',
                  onTap: () {
                    Navigator.pop(context);
                    _pickPhoto(ImageSource.gallery);
                  },
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  @override
  void dispose() {
    if (!_photoSaved) _deleteLocalPhoto(_newPhotoPath);
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save(
    List<CategoryModel> categories,
    List<WalletModel> wallets,
  ) async {
    if (!_formKey.currentState!.validate()) return;

    final user = ref.read(authStateProvider).valueOrNull;
    if (user == null) return;

    _categoryId ??=
        categories.where((c) => c.type == _type).map((c) => c.id).firstOrNull;
    _walletId ??=
        wallets.where((w) => w.isDefault).map((w) => w.id).firstOrNull ??
            wallets.firstOrNull?.id;

    if (_categoryId == null || _walletId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng tạo danh mục và ví trước')),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final repo = ref.read(transactionRepositoryProvider);
      final amount = parseVietnameseMoney(_amountController.text);

      final model = TransactionModel(
        id: widget.transaction?.id ?? const Uuid().v4(),
        userId: user.id,
        walletId: _walletId!,
        categoryId: _categoryId!,
        amount: amount,
        type: _type,
        date: _date,
        note: _noteController.text.isEmpty ? null : _noteController.text,
        photoPath: _photoPath,
      );

      if (_isEditing) {
        await repo.update(widget.transaction!, model);
      } else {
        await repo.create(model);
      }

      _photoSaved = true;
      if (_isEditing && widget.transaction!.photoPath != _photoPath) {
        await _deleteLocalPhoto(widget.transaction!.photoPath);
      }

      if (_type == TransactionType.expense) {
        await ref.read(budgetRepositoryProvider).checkBudgetAlertForCategory(
              userId: user.id,
              categoryId: _categoryId!,
            );
      }

      ref.invalidate(transactionsProvider);
      ref.invalidate(filteredTransactionsProvider);
      ref.invalidate(dashboardSummaryProvider);
      ref.invalidate(walletsProvider);
      ref.invalidate(categoryBreakdownProvider);
      ref.invalidate(budgetsProvider);

      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final walletsAsync = ref.watch(walletsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Sửa giao dịch' : 'Thêm giao dịch'),
      ),
      body: categoriesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('Lỗi: $e')),
        data: (categories) => walletsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Lỗi: $e')),
          data: (wallets) => _buildForm(categories, wallets),
        ),
      ),
    );
  }

  Widget _buildForm(List<CategoryModel> categories, List<WalletModel> wallets) {
    final filteredCategories =
        categories.where((c) => c.type == _type).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SegmentedButton<TransactionType>(
              segments: const [
                ButtonSegment(
                  value: TransactionType.expense,
                  label: Text('Chi tiêu'),
                  icon: Icon(Icons.remove),
                ),
                ButtonSegment(
                  value: TransactionType.income,
                  label: Text('Thu nhập'),
                  icon: Icon(Icons.add),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (s) {
                setState(() {
                  _type = s.first;
                  _categoryId = null;
                });
              },
            ),
            const SizedBox(height: 18),
            _buildPhotoCard(),
            const SizedBox(height: 24),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              inputFormatters: [VietnameseMoneyInputFormatter()],
              decoration: const InputDecoration(
                labelText: 'Số tiền',
                prefixIcon: Icon(Icons.attach_money),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Nhập số tiền';
                if (parseVietnameseMoney(v) <= 0) return 'Số tiền không hợp lệ';
                return null;
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _categoryId ??
                  (filteredCategories.isNotEmpty
                      ? filteredCategories.first.id
                      : null),
              decoration: const InputDecoration(
                labelText: 'Danh mục',
                prefixIcon: Icon(Icons.category_outlined),
              ),
              items: filteredCategories
                  .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.name)))
                  .toList(),
              onChanged: (v) => setState(() => _categoryId = v),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _walletId ??
                  (wallets.isNotEmpty
                      ? (wallets.where((w) => w.isDefault).firstOrNull ??
                              wallets.first)
                          .id
                      : null),
              decoration: const InputDecoration(
                labelText: 'Ví',
                prefixIcon: Icon(Icons.account_balance_wallet_outlined),
              ),
              items: wallets
                  .map(
                      (w) => DropdownMenuItem(value: w.id, child: Text(w.name)))
                  .toList(),
              onChanged: (v) => setState(() => _walletId = v),
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ngày giao dịch'),
              subtitle: Text(
                '${_date.day}/${_date.month}/${_date.year}',
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _date,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now().add(const Duration(days: 365)),
                );
                if (picked != null) setState(() => _date = picked);
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _noteController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Ghi chú (tùy chọn)',
                prefixIcon: Icon(Icons.notes),
              ),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _loading ? null : () => _save(categories, wallets),
              style: FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
              ),
              child: _loading
                  ? const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isEditing ? 'Cập nhật' : 'Lưu giao dịch'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoCard() {
    final hasPhoto = _photoPath != null && _photoPath!.isNotEmpty;
    return GestureDetector(
      onTap: _showPhotoSource,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: hasPhoto ? 210 : 124,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C20),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: .08)),
        ),
        child: hasPhoto
            ? Stack(fit: StackFit.expand, children: [
                if (kIsWeb)
                  Image.network(_photoPath!, fit: BoxFit.cover)
                else
                  Image.file(
                    File(_photoPath!),
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_outlined, size: 42)),
                  ),
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.black.withValues(alpha: .58)
                        ],
                      ),
                    ),
                  ),
                ),
                const Positioned(
                  left: 16,
                  bottom: 15,
                  child: Row(children: [
                    Icon(Icons.camera_alt_rounded, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Chạm để thay ảnh',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w800)),
                  ]),
                ),
                Positioned(
                  right: 10,
                  top: 10,
                  child: IconButton.filled(
                    tooltip: 'Xóa ảnh',
                    onPressed: _removePhoto,
                    style:
                        IconButton.styleFrom(backgroundColor: Colors.black54),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ),
              ])
            : const Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                    CircleAvatar(
                      radius: 25,
                      backgroundColor: Color(0xFF283A4D),
                      child: Icon(Icons.camera_alt_rounded,
                          color: Color(0xFF6EADE5), size: 27),
                    ),
                    SizedBox(height: 10),
                    Text('Chụp ảnh hóa đơn',
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    SizedBox(height: 3),
                    Text('Hoặc chọn ảnh từ thư viện',
                        style: TextStyle(color: Colors.white54, fontSize: 12)),
                  ]),
      ),
    );
  }
}

class _PhotoSourceButton extends StatelessWidget {
  const _PhotoSourceButton(
      {required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FilledButton.tonal(
        onPressed: onTap,
        style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 22),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18))),
        child: Column(children: [
          Icon(icon, size: 32),
          const SizedBox(height: 8),
          Text(label)
        ]),
      );
}
