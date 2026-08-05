import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';

void main() async {
  await bootstrap();
  runApp(
    ProviderScope(
      child: ExpenseManagerApp(),
    ),
  );
}
