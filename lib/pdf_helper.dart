import 'dart:typed_data';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:flutter/foundation.dart';

class PDFHelper {
  /// Extracts plain text from PDF bytes using Syncfusion PDF library.
  static Future<String> extractText(Uint8List bytes) async {
    try {
      // 1. Create a PDF document instance from the input bytes
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      
      // 2. Extract text from the whole document using PdfTextExtractor
      final PdfTextExtractor extractor = PdfTextExtractor(document);
      final String extractedText = extractor.extractText();
      
      // 3. Cleanup and dispose the document resources
      document.dispose();
      
      if (extractedText.trim().isEmpty) {
        return "Could not find any readable text in this document.";
      }
      
      return extractedText;
    } catch (e) {
      debugPrint('❌ PDF Analysis Error: $e');
      return 'Error extracting text: $e';
    }
  }

  /// Extracts text from simple UTF-8 text files.
  static String extractTextFromRaw(List<int> bytes) {
    try {
      return String.fromCharCodes(bytes);
    } catch (e) {
      debugPrint('❌ Text File Error: $e');
      return 'Error reading text file: $e';
    }
  }
}
