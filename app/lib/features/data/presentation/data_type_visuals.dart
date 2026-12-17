import 'package:material_ui/material_ui.dart';

import '../../../core/i18n/app_strings.dart';
import '../../../core/models/data_item.dart';

IconData dataTypeIcon(DataType type) => switch (type) {
  DataType.note => Icons.sticky_note_2_outlined,
  DataType.link => Icons.link,
  DataType.file => Icons.insert_drive_file_outlined,
  DataType.card => Icons.style_outlined,
  DataType.list => Icons.checklist,
  DataType.dictionary => Icons.menu_book_outlined,
  DataType.table => Icons.table_chart_outlined,
  DataType.code => Icons.code,
};

String dataTypeLabel(AppStrings strings, DataType type) => switch (type) {
  DataType.note => strings.typeNote,
  DataType.link => strings.typeLink,
  DataType.file => strings.typeFile,
  DataType.card => strings.typeCard,
  DataType.list => strings.typeList,
  DataType.dictionary => strings.typeDictionary,
  DataType.table => strings.typeTable,
  DataType.code => strings.typeCode,
};
