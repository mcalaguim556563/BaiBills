import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

import 'bill_repository.dart';
import 'sqlite_bill_repository.dart';

BillRepository createRepository() {
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS) {
    return SqliteBillRepository();
  }
  return PrefsBillRepository();
}
