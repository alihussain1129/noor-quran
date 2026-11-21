// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appName => 'نُور';

  @override
  String get tagline => 'نُورُكَ الْيَوْمِيُّ.';

  @override
  String get tabHome => 'الرَّئِيسِيَّة';

  @override
  String get tabPrayer => 'الصَّلَاة';

  @override
  String get tabWallpaper => 'الْخَلْفِيَّات';

  @override
  String get tabQuran => 'الْقُرْآن';

  @override
  String get tabMore => 'الْمَزِيد';

  @override
  String get wallpaperStudio => 'اسْتُودْيُو الْخَلْفِيَّات';

  @override
  String get salam => 'السَّلَامُ عَلَيْكُمْ';

  @override
  String get greetingMorning => 'صَبَاحُ الْخَيْر';

  @override
  String get greetingAfternoon => 'طَابَ يَوْمُكَ';

  @override
  String get greetingEvening => 'مَسَاءُ الْخَيْر';

  @override
  String get nextPrayerTitle => 'الصَّلَاةُ الْقَادِمَة';

  @override
  String get nextPrayerNote =>
      'تُحْسَبُ مَوَاقِيتُ الصَّلَاةِ عَلَى جِهَازِكَ. سَيَتَوَفَّرُ الْإِعْدَادُ فِي تَحْدِيثٍ قَادِم.';

  @override
  String get dailyVerseTitle => 'آيَةُ الْيَوْم';

  @override
  String get dailyVerseNote =>
      'لَا يُضَافُ نَصُّ الْقُرْآنِ إِلَّا بَعْدَ التَّحَقُّقِ مِنْ مَصْدَرِهِ وَتَرْخِيصِه.';

  @override
  String get quickAccess => 'وُصُولٌ سَرِيع';

  @override
  String get appearance => 'الْمَظْهَر';

  @override
  String get themeSystem => 'النِّظَام';

  @override
  String get themeLight => 'فَاتِح';

  @override
  String get themeDark => 'دَاكِن';

  @override
  String get language => 'اللُّغَة';

  @override
  String get languageSystem => 'النِّظَام';

  @override
  String get sections => 'الْأَقْسَام';

  @override
  String get notBuiltYet => 'لَمْ يُنْجَزْ بَعْد';

  @override
  String plannedFor(String milestone) {
    return 'مُخَطَّطٌ لَهُ فِي $milestone';
  }

  @override
  String get itemHadith => 'الْحَدِيث';

  @override
  String get itemDuas => 'الْأَدْعِيَةُ وَالْأَذْكَار';

  @override
  String get itemQibla => 'الْقِبْلَة';

  @override
  String get itemCalendar => 'التَّقْوِيمُ الْهِجْرِيّ';

  @override
  String get itemRamadan => 'رَمَضَان';

  @override
  String get itemAudio => 'الْمَكْتَبَةُ الصَّوْتِيَّة';

  @override
  String get itemBookmarks => 'الْعَلَامَاتُ الْمَرْجِعِيَّة';

  @override
  String get itemFamily => 'تَفْضِيلَاتُ الْعَائِلَة';

  @override
  String get itemSources => 'مَصَادِرُ الْمُحْتَوَى وَالتَّرَاخِيص';

  @override
  String get aboutTitle => 'عَنْ نُور';

  @override
  String get aboutBody =>
      'نُورٌ رَفِيقٌ إِسْلَامِيٌّ خَاصٌّ يَعْمَلُ دُونَ إِنْتَرْنِتَ أَوَّلًا. لَا يَتَطَلَّبُ حِسَابًا وَلَا يَرْفَعُ مَوْقِعَكَ أَوْ سِجِلَّ قِرَاءَتِك.';

  @override
  String get aboutFonts =>
      'الْخُطُوط: Manrope وNoto Naskh Arabic وNoto Nastaliq Urdu، بِتَرْخِيصِ SIL Open Font License 1.1.';

  @override
  String get sourcesIntro =>
      'كُلُّ مَصْدَرٍ مُدْرَجٌ هُنَا مَعَ حَالَةِ تَرْخِيصِهِ. لَا يُضَافُ الْمُحْتَوَى الدِّينِيُّ إِلَّا بَعْدَ التَّحَقُّقِ مِنْ مَصْدَرِهِ وَتَرْخِيصِه.';

  @override
  String get statusUnverified => 'غَيْرُ مُتَحَقَّقٍ مِنْه';

  @override
  String get statusLicencePending => 'التَّرْخِيصُ قَيْدَ الْمُرَاجَعَة';

  @override
  String get statusVerified => 'مُتَحَقَّقٌ مِنْه';

  @override
  String get statusRejected => 'مَرْفُوض';

  @override
  String get redistributionLabel => 'إِعَادَةُ التَّوْزِيع';

  @override
  String get offlineLabel => 'التَّخْزِينُ دُونَ إِنْتَرْنِت';

  @override
  String get permissionYes => 'مَسْمُوح';

  @override
  String get permissionNo => 'غَيْرُ مَسْمُوح';

  @override
  String get permissionUnknown => 'غَيْرُ مَعْلُوم';

  @override
  String get noLicenceRecord => 'لا يوجد سجل للترخيص';

  @override
  String get canBundleNo => 'غير مُصرَّح بإدراجه ضمن التطبيق';

  @override
  String get canBundleYes => 'مُصرَّح بإدراجه ضمن التطبيق';

  @override
  String get quranReaderTitle => 'الْقُرْآنُ الْكَرِيم';

  @override
  String get surahWord => 'سُورَة';

  @override
  String get versesWord => 'آيَات';

  @override
  String get quranNotInstalled =>
      'لَمْ يُثَبَّتِ النَّصُّ الْقُرْآنِيُّ بَعْد. يُضَافُ فَقَطْ بَعْدَ التَّحَقُّقِ مِنْ تَرْخِيصِ مَصْدَرِه.';

  @override
  String get quranCredit =>
      'النَّصُّ الْقُرْآنِيُّ: مَشْرُوعُ تَنْزِيل، بِرُخْصَةِ CC BY 3.0. لَمْ يُغَيَّرِ النَّصّ. الْمَصْدَرُ وَالتَّحْدِيثَات: tanzil.net';

  @override
  String get readerSurahNotFound => 'السورة غير موجودة';

  @override
  String get readerReadingSettings => 'إعدادات القراءة';

  @override
  String get readerAyahByAyah => 'آيةً آيةً';

  @override
  String get readerContinuous => 'عرض متواصل';

  @override
  String get readerBookmarkRemove => 'إزالة الإشارة المرجعية';

  @override
  String readerBookmarkAyah(int number) {
    return 'إضافة إشارة مرجعية إلى الآية $number';
  }

  @override
  String get readerPlay => 'تشغيل';

  @override
  String get readerBookmark => 'إشارة مرجعية';

  @override
  String get readerCopy => 'نسخ';

  @override
  String get readerTafseer => 'التفسير';

  @override
  String get readerPrevAyah => 'الآية السابقة';

  @override
  String get readerPrevSurah => 'السورة السابقة';

  @override
  String get readerNextAyah => 'الآية التالية';

  @override
  String get readerNextSurah => 'السورة التالية';

  @override
  String get readerGoToAyah => 'الانتقال إلى آية';

  @override
  String get readerCancel => 'إلغاء';

  @override
  String get readerGo => 'اذهب';

  @override
  String readerEnterNumber(int count) {
    return 'أدخل رقمًا من 1 إلى $count';
  }

  @override
  String readerArabicSize(int size) {
    return 'حجم الخط العربي: $size';
  }

  @override
  String readerLineHeight(String height) {
    return 'ارتفاع السطر: $height';
  }

  @override
  String get readerTranslations => 'الترجمات';

  @override
  String get readerTranslationTitle => 'الترجمة';

  @override
  String get readerNoTranslation =>
      'لم تُثبَّت أي ترجمة بعد. لن تُضاف الترجمات الأردية والإنجليزية إلا بعد التحقق من مصدر كلٍّ منها وترخيصه.';

  @override
  String get readerViewSources => 'عرض المصادر';

  @override
  String get readerNoAudio =>
      'لم يُثبَّت أي محتوى صوتي بعد. لن يُضاف إلا بعد التحقق من مصدر التلاوة وترخيصه.';

  @override
  String get readerNoTafseer =>
      'لم يُثبَّت أي تفسير بعد. لن يُضاف إلا بعد التحقق من مصدره وترخيصه.';

  @override
  String readerCopied(String ref) {
    return 'تم نسخ $ref';
  }

  @override
  String get readerJuz => 'الجزء';

  @override
  String get readerPage => 'الصفحة';

  @override
  String get readerAyah => 'الآية';

  @override
  String get typeMakki => 'مكية';

  @override
  String get typeMadani => 'مدنية';

  @override
  String tafseerTitle(String ref) {
    return 'تفسير $ref';
  }

  @override
  String get tafseerCouldNotRead => 'تعذّرت قراءة هذا التفسير.';

  @override
  String get tafseerNoEntry => 'لا توجد مادة في هذا التفسير لهذه الآية.';

  @override
  String tafseerCovers(int start, int end) {
    return 'يشمل الآيات $start-$end';
  }

  @override
  String get sourcesNotClearedRelease =>
      'مذكور أنه مخصص للاستخدام غير التجاري. غير مُصرَّح بإصداره.';

  @override
  String get quranSearchAyahs => 'البحث في الآيات';

  @override
  String get quranSearchHint =>
      'ابحث في النص العربي أو اسم السورة أو المعنى أو الرقم';

  @override
  String get quranClear => 'مسح';

  @override
  String get quranFilterAll => 'الكل';

  @override
  String get quranFavouriteSurahs => 'السور المفضلة';

  @override
  String get quranSortedAz => 'مرتبة أبجديًا. اضغط للترتيب وفق ترتيب المصحف';

  @override
  String get quranMushafOrder => 'وفق ترتيب المصحف. اضغط للترتيب الأبجدي';

  @override
  String get quranContinueReading => 'متابعة القراءة';

  @override
  String quranContinueSubtitle(String surah, int number) {
    return '$surah · الآية $number';
  }

  @override
  String quranLastRead(int number) {
    return 'آخر موضع للقراءة · الآية $number';
  }

  @override
  String get quranRemoveFavourite => 'إزالة من المفضلة';

  @override
  String get quranAddFavourite => 'إضافة إلى المفضلة';

  @override
  String get quranNoFavourites =>
      'لا توجد سور مفضلة بعد.\nاضغط على النجمة بجانب أي سورة لإضافتها إلى المفضلة.';

  @override
  String get quranNoSurahMatch => 'لا توجد سورة تطابق بحثك.';

  @override
  String get searchHint => 'ابحث في النص العربي أو أدخل رقم آية مثل 2:255';

  @override
  String get searchPrompt => 'اكتب كلمات عربية أو رقم آية مثل 2:255.';

  @override
  String get searchNoResults => 'لا توجد آيات مطابقة.';

  @override
  String searchShowingFirst(int count) {
    return 'تُعرض أول $count نتيجة. أضف كلمات أخرى لتضييق نطاق البحث.';
  }

  @override
  String get bookmarksEmpty =>
      'لا توجد إشارات مرجعية بعد. اضغط على أيقونة الإشارة المرجعية أثناء القراءة.';

  @override
  String bookmarksAyahN(int number) {
    return 'الآية $number';
  }

  @override
  String get itemDhikr => 'الذِّكْر';

  @override
  String get prayerFajr => 'الفجر';

  @override
  String get prayerSunrise => 'الشروق';

  @override
  String get prayerDhuhr => 'الظهر';

  @override
  String get prayerAsr => 'العصر';

  @override
  String get prayerMaghrib => 'المغرب';

  @override
  String get prayerIsha => 'العشاء';

  @override
  String get prayerLocationNeeded =>
      'تحتاج أوقات الصلاة إلى موقعك التقريبي. يبقى الموقع على هذا الهاتف ولا يُرفع أبدًا.';

  @override
  String get prayerUseLocation => 'استخدم موقعي';

  @override
  String get prayerUpdateLocation => 'تحديث الموقع';

  @override
  String get prayerServicesOff =>
      'الموقع متوقف على هذا الهاتف. شغّله ثم حاول مرة أخرى.';

  @override
  String get prayerDenied =>
      'تم رفض إذن الموقع، لذلك لا يمكن عرض الأوقات. يمكنك المحاولة مرة أخرى.';

  @override
  String get prayerDeniedForever =>
      'إذن الموقع محظور. اسمح به لتطبيق نور من إعدادات الهاتف ثم حاول مرة أخرى.';

  @override
  String get prayerUnavailable =>
      'تعذّر تحديد موقعك. حاول مرة أخرى في مكان مفتوح أو بإشارة أفضل.';

  @override
  String get prayerMethod => 'طريقة الحساب';

  @override
  String get prayerAsrSetting => 'حساب العصر';

  @override
  String get prayerAsrHanafi => 'حنفي';

  @override
  String get prayerAsrStandard => 'المعتاد (شافعي، مالكي، حنبلي)';

  @override
  String get prayerDisclaimer =>
      'تُحسب الأوقات على هاتفك وقد تختلف ببضع دقائق عن جدول مسجدك المحلي.';

  @override
  String get nextPrayerSetup => 'اضغط للسماح بموقعك التقريبي وعرض أوقات اليوم.';

  @override
  String get qiblaNeedLocation =>
      'تُحسب القبلة من موقعك المحفوظ. حدّد موقعك في الصلاة أولًا.';

  @override
  String get qiblaOpenPrayer => 'افتح الصلاة';

  @override
  String get qiblaDirection => 'اتجاه القبلة';

  @override
  String get qiblaWaiting => 'بانتظار البوصلة…';

  @override
  String get qiblaNoSensor =>
      'لا يحتوي هذا الهاتف على مستشعر بوصلة أو أنه لا يستجيب. الاتجاه معطى بالدرجات من الشمال.';

  @override
  String get qiblaAligned => 'أنت تواجه القبلة';

  @override
  String get qiblaCalibrate =>
      'إذا كان القرص يهتز فحرّك الهاتف على شكل رقم ثمانية لمعايرته. أبعده عن المعادن والمغناطيس.';

  @override
  String get qiblaNote =>
      'تختلف دقة البوصلة من هاتف لآخر. قارنها باتجاه قبلة معروف، مثل مسجدك المحلي.';

  @override
  String get qiblaStaticDial =>
      'القرص أدناه ثابت لا يتحرك. الشمال في الأعلى والعلامة الذهبية تُظهر اتجاه القبلة من الشمال. استخدم بوصلة هاتف آخر أو معلمًا معروفًا لتحديد الشمال.';

  @override
  String get wallpaperSurah => 'سورة';

  @override
  String get wallpaperAyah => 'آية';

  @override
  String get wallpaperBackground => 'الخلفية';

  @override
  String get wallpaperSave => 'حفظ في المعرض';

  @override
  String get wallpaperSaved => 'تم الحفظ في المعرض.';

  @override
  String get wallpaperSaveFailed => 'تعذّر حفظ الصورة.';

  @override
  String get wallpaperNeedQuran =>
      'نص القرآن غير مثبّت بعد، فلا يوجد ما يُعرض.';

  @override
  String get wallpaperSet => 'تعيين كخلفية';

  @override
  String get wallpaperHome => 'الشاشة الرئيسية';

  @override
  String get wallpaperLock => 'شاشة القفل';

  @override
  String get wallpaperBoth => 'الشاشة الرئيسية وشاشة القفل';

  @override
  String get wallpaperSetDone => 'تم تحديث الخلفية.';

  @override
  String get wallpaperSetFailed => 'تعذّر تعيين الخلفية.';

  @override
  String get wallpaperLive => 'تعيين كخلفية حية';

  @override
  String get wallpaperLiveFailed => 'تعذّر فتح شاشة الخلفية الحية.';
}
