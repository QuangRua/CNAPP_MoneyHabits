class WalletTransferModel {
  const WalletTransferModel({
    required this.id,
    required this.userId,
    required this.fromWalletId,
    required this.toWalletId,
    required this.amount,
    required this.date,
    this.note,
    this.fromWalletName,
    this.toWalletName,
  });

  final String id;
  final String userId;
  final String fromWalletId;
  final String toWalletId;
  final double amount;
  final DateTime date;
  final String? note;
  final String? fromWalletName;
  final String? toWalletName;

  Map<String, dynamic> toMap() => {
        'id': id,
        'user_id': userId,
        'from_wallet_id': fromWalletId,
        'to_wallet_id': toWalletId,
        'amount': amount,
        'date': date.toIso8601String(),
        'note': note,
      };

  factory WalletTransferModel.fromMap(Map<String, dynamic> map) =>
      WalletTransferModel(
        id: map['id'] as String,
        userId: map['user_id'] as String,
        fromWalletId: map['from_wallet_id'] as String,
        toWalletId: map['to_wallet_id'] as String,
        amount: (map['amount'] as num).toDouble(),
        date: DateTime.parse(map['date'] as String),
        note: map['note'] as String?,
        fromWalletName: map['from_wallet_name'] as String?,
        toWalletName: map['to_wallet_name'] as String?,
      );
}
