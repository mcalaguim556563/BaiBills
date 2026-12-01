import 'bill_repository.dart';
import 'sqlite_bill_repository.dart';

BillRepository createRepository() => SqliteBillRepository();
