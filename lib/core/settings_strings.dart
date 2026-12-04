/// Dari texts for the settings page.
class SettingsStrings {
  SettingsStrings._();

  static const title = 'تنظیمات';
  static const hawalaProfile = 'پروفایل صرافی';
  static const khorakaProfile = 'پروفایل فروشگاه';
  static const name = 'نام';
  static const phone = 'شماره تماس';
  static const logo = 'لوگو';
  static const chooseLogo = 'انتخاب لوگو';
  static const changeLogo = 'تغییر لوگو';
  static const save = 'ذخیره';
  static const saved = 'ذخیره شد';
  static const cancel = 'لغو';
  static const error = 'خطا';

  // Backup (Google Drive)
  static const backupTitle = 'کاپی حساب‌ها (گوگل درایف)';
  static const backupHelp =
      'با جیمیل خود وارد شوید. بعد از آن، اپلیکیشن هر روز خودش یک کاپی از '
      'تمام حساب‌ها را در گوگل درایف شما می‌گذارد.';
  static const account = 'جیمیل';
  static const lastBackup = 'آخرین کاپی';
  static const noBackupYet = 'هنوز کاپی گرفته نشده است';
  static const signIn = 'ورود با جیمیل';
  static const signOut = 'خروج از جیمیل';
  static const signOutConfirm =
      'بعد از خروج، کاپی خودکار روزانه گرفته نمی‌شود. کاپی‌های قبلی در گوگل درایف می‌مانند.';
  static const signingIn = 'در حال ورود...';
  static const signingOut = 'در حال خروج...';
  static const signInCanceled = 'ورود لغو شد';
  static const backupNow = 'کاپی گرفتن اکنون';
  static const backingUp = 'در حال کاپی گرفتن...';
  static const backupDone = 'کاپی در گوگل درایف ذخیره شد';
  static const restore = 'بازگرداندن حساب‌ها از گوگل درایف';
  static const restoreNewPhone = 'بازگرداندن حساب‌ها (موبایل نو)';
  static const downloading = 'در حال گرفتن کاپی از گوگل درایف...';
  static const noBackupFound = 'هیچ کاپی در گوگل درایف این جیمیل پیدا نشد';
  static const restoreConfirm =
      'تمام حساب‌های فعلی این موبایل با حساب‌های کاپی عوض می‌شوند. ادامه می‌دهید؟';
  static const todayCopy = 'کاپی امروز';
  static const yesterdayCopy = 'کاپی دیروز';
  static const restoreDone = 'حساب‌ها دوباره آمدند ✔';

  // PIN
  static const pinTitle = 'رمز اپلیکیشن';
  static const changePin = 'تغییر رمز';
  static const currentPin = 'رمز فعلی';
  static const newPin = 'رمز نو';
  static const repeatPin = 'تکرار رمز نو';
  static const pinTooShort = 'رمز باید حداقل ۴ رقم باشد';
  static const pinMismatch = 'رمزها یکسان نیستند';
  static const pinWrong = 'رمز فعلی درست نیست';
  static const pinChanged = 'رمز تغییر کرد';

  // Gmail ownership of this phone's data
  static const appPin = 'رمز اپلیکیشن';
  static const confirm = 'تأیید';
  static const wrongAppPin = 'رمز اپلیکیشن درست نیست.';
  static const transferTitle = 'انتقال حساب‌ها به جیمیل دیگر';
  static const transferHelp =
      'اگر می‌خواهید حساب‌های این موبایل از این به بعد در جیمیل دیگری کاپی '
      'شوند، رمز اپلیکیشن را بنویسید و بعد جیمیل نو را انتخاب کنید.';
  static const foreignBackupTitle = 'کاپی از جیمیل دیگر';
  static String foreignBackupHelp(String? from, String? owner) =>
      'این کاپی از جیمیل ${from ?? 'دیگری'} است، نه از صاحب حساب‌های این '
      'موبایل${owner == null ? '' : ' ($owner)'}. اگر بازگردانده شود، تمام '
      'حساب‌های فعلی این موبایل با حساب‌های آن جیمیل عوض می‌شوند.\n\n'
      'برای ادامه رمز اپلیکیشن را بنویسید.';
  static String ownerInfo(String owner) => 'حساب‌های این موبایل متعلق به: $owner';

  // Automatic backup / sync
  static const autoBackupOn =
      'کاپی خودکار فعال شد. از این به بعد هر ثبت، ویرایش و باطل کردن خودش '
      'در گوگل درایف کاپی می‌شود.';
  static const decisionTitle = 'در گوگل درایف کاپی موجود است';
  static const decisionMessage =
      'هم در این موبایل حساب ثبت شده و هم در گوگل درایف این جیمیل کاپی '
      'قبلی موجود است.\n\n'
      '• «بازگرداندن از گوگل درایف»: حساب‌های این موبایل با کاپی گوگل درایف '
      'عوض می‌شوند.\n'
      '• «نگه داشتن حساب‌های این موبایل»: حساب‌های این موبایل به عنوان کاپی '
      'نو ذخیره می‌شوند (کاپی‌های قبلی هم تا مدتی در گوگل درایف می‌مانند).';
  static const restoreFromDrive = 'بازگرداندن از گوگل درایف';
  static const keepLocal = 'نگه داشتن حساب‌های این موبایل';
  static const copyFrom = 'تاریخ کاپی';
  static const pendingChanges = 'تغییرات در صف';
  static const syncUpToDate = 'همه چیز در گوگل درایف کاپی شده است';
  static const syncPending = 'تغییرات نو در صف کاپی هستند';
  static const syncSyncing = 'در حال کاپی گرفتن…';
  static const syncOffline =
      'انترنت وصل نیست. تغییرات در صف می‌مانند و بعد از وصل شدن فرستاده می‌شوند.';
  static const syncError = 'کاپی آخر ناکام شد؛ دوباره کوشش می‌شود.';
  static const syncNeedsRestore =
      'این موبایل خالی است ولی در گوگل درایف کاپی موجود است. اول حساب‌ها را بازگردانید.';
  static const syncNotConnected = 'جیمیل وصل نیست';
}