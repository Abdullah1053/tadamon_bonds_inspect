class AppConstants {
  AppConstants._();

  static const String appTitle = 'سندات التضامن';
  static const String defaultBaseUrl = 'https://test.althuraya-yemen.com';
  static const String syncMetaEndpoint = '/api/v1/sync/meta';
  static const String syncSnapshotEndpoint = '/api/v1/sync/snapshot';
  static const String exportExcelEndpoint = '/api/v1/sync/export-excel';
  static const String excelFileName = 'مجموع تقارير السندات.xlsx';
  static const String exportsFolder = 'exports';

  static const String prefBaseUrl = 'server_url';
  static const String prefApiKey = 'api_key';
  static const String prefLastSyncedAt = 'last_synced_at';
  static const String prefStacksCount = 'cached_stacks_count';
  static const String prefBondsCount = 'cached_bonds_count';
  static const String prefItemsCount = 'cached_items_count';
  static const String prefSchemaVersion = 'cached_schema_version';

  static const int nearbySerialWindow = 25;
  static const int dbVersion = 2;
  static const String dbName = 'tadamon_bonds.db';
  static const String bondImagesFolder = 'bond_images';
}
