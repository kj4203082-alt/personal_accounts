/// بخش‌های اپلیکیشن؛ هر بخش حساب جدا دارد.
enum Section { hawala, khoraka }

/// رسید: شخص به شما داد. برد: شخص از شما برد.
enum TxType { receive, give }

/// پول‌ها. مبلغ همیشه به کوچک‌ترین واحد ذخیره می‌شود:
/// دالر و یورو ×۱۰۰ (سنت)، بقیه همان عدد کامل.
enum Currency {
  afn(1),
  irt(1),
  usd(100),
  kaldar(1),
  eur(100);

  const Currency(this.factor);

  /// ضریب تبدیل واحد اصلی به کوچک‌ترین واحد.
  final int factor;
}