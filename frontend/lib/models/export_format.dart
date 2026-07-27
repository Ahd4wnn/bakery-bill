/// Mirrors the backend's `format` query param exactly -- keep in sync with
/// `exportBuilders.ts`'s `ExportFormat`.
enum ExportFormat {
  csv,
  xlsx,
  pdf,
  docx;

  String get fileExtension => name;

  String get mimeType => switch (this) {
    ExportFormat.csv => 'text/csv',
    ExportFormat.xlsx => 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    ExportFormat.pdf => 'application/pdf',
    ExportFormat.docx => 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  };
}
