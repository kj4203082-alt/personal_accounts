import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';

import '../../data/models/enums.dart';
import 'app_theme.dart';

/// One place for the money colors, so every page (and PDF) matches:
/// green for credit / positive balance / رسید, red for debt / برد / بردگی.
extension MoneyColors on ColorScheme {
  /// طلب — green.
  Color get credit => AppColors.credit;

  /// برد / بردگی / قرض — red.
  Color get debt => AppColors.debt;

  /// رسید green, برد red.
  Color ofTx(TxType type) => type == TxType.receive ? credit : debt;

  /// Soft background matching [ofTx].
  Color tintOfTx(TxType type) =>
      type == TxType.receive ? AppColors.creditTint : AppColors.debtTint;

  /// Green for a positive balance, red for a negative one.
  Color ofBalance(int value) => value >= 0 ? credit : debt;
}

/// Same green as [AppColors.credit], for PDFs.
const pdfCreditColor = PdfColor.fromInt(0xFF15803D);

/// Same red as [AppColors.debt], for PDFs.
const pdfDebtColor = PdfColor.fromInt(0xFFD32F2F);

/// Brand green for PDF headers.
const pdfBrandColor = PdfColor.fromInt(0xFF0B6E4F);
