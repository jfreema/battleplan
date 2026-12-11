/// The documents feature's public parts (ARCH §5.2 rule 7). Other features
/// import this file, never documents' presentation/ files.
library;

// The PDF viewer, which a ledger receipt opens in too (#182), and which
// tests swap for a stand-in.
export 'presentation/document_screen.dart' show PdfViewBuilder, pdfViewProvider;
