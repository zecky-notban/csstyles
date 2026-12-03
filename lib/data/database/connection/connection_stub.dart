import 'package:drift/drift.dart';

QueryExecutor openConnection() => throw UnsupportedError(
  'No database implementation is available on this platform.',
);

QueryExecutor inMemoryConnection() => throw UnsupportedError(
  'No in-memory database is available on this platform.',
);
