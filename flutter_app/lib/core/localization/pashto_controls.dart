import 'package:cupertino_ui/cupertino_ui.dart'
    show
        CupertinoLocalizations,
        DefaultCupertinoLocalizations,
        DatePickerDateOrder;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

const posDelegates = <LocalizationsDelegate<dynamic>>[
  _PashtoDelegate(),
  ...GlobalMaterialLocalizations.delegates,
];

class _PashtoDelegate extends LocalizationsDelegate<CupertinoLocalizations> {
  const _PashtoDelegate();
  @override
  bool isSupported(Locale locale) => locale.languageCode == 'ps';
  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      SynchronousFuture<CupertinoLocalizations>(const _PashtoControls());
  @override
  bool shouldReload(_PashtoDelegate old) => false;
}

// Flutter's Material delegate includes Pashto, but its Cupertino counterpart does not.
class _PashtoControls extends DefaultCupertinoLocalizations {
  const _PashtoControls();
  @override
  DatePickerDateOrder get datePickerDateOrder => DatePickerDateOrder.dmy;
  @override
  String datePickerMonth(int monthIndex) =>
      DateFormat.MMMM('ps').format(DateTime(2020, monthIndex));
  @override
  String datePickerStandaloneMonth(int monthIndex) =>
      datePickerMonth(monthIndex);
  @override
  String datePickerDayOfMonth(int dayIndex, [int? weekDay]) =>
      dayIndex.toString();
  @override
  String datePickerHourSemanticsLabel(int hour) => 'ساعت $hour';
  @override
  String datePickerMinuteSemanticsLabel(int minute) => '$minute دقیقې';
  @override
  String datePickerMediumDate(DateTime date) =>
      DateFormat.MMMEd('ps').format(date);
  @override
  String tabSemanticsLabel({required int tabIndex, required int tabCount}) =>
      'له $tabCount څخه $tabIndex';
  @override
  String timerPickerHourLabel(int hour) => hour == 1 ? 'ساعت' : 'ساعتونه';
  @override
  List<String> get timerPickerHourLabels => const ['ساعت', 'ساعتونه'];
  @override
  String timerPickerMinuteLabel(int minute) => minute == 1 ? 'دقیقه' : 'دقیقې';
  @override
  List<String> get timerPickerMinuteLabels => const ['دقیقه', 'دقیقې'];
  @override
  String timerPickerSecondLabel(int second) => second == 1 ? 'ثانیه' : 'ثانیې';
  @override
  List<String> get timerPickerSecondLabels => const ['ثانیه', 'ثانیې'];
  @override
  String get anteMeridiemAbbreviation => 'له غرمې مخکې';
  @override
  String get postMeridiemAbbreviation => 'له غرمې وروسته';
  @override
  String get todayLabel => 'نن';
  @override
  String get alertDialogLabel => 'خبرتیا';
  @override
  String get cutButtonLabel => 'پرې کړه';
  @override
  String get copyButtonLabel => 'کاپي';
  @override
  String get pasteButtonLabel => 'ونښلوه';
  @override
  String get clearButtonLabel => 'پاک کړه';
  @override
  String get noSpellCheckReplacementsLabel => 'بدیل ونه موندل شو';
  @override
  String get selectAllButtonLabel => 'ټول وټاکه';
  @override
  String get lookUpButtonLabel => 'ولټوه';
  @override
  String get searchWebButtonLabel => 'په انټرنېټ کې ولټوه';
  @override
  String get shareButtonLabel => 'شریک کړه';
  @override
  String get searchTextFieldPlaceholderLabel => 'لټون';
  @override
  String get modalBarrierDismissLabel => 'وتړه';
  @override
  String get menuDismissLabel => 'لړلیک وتړه';
  @override
  String get cancelButtonLabel => 'لغوه';
  @override
  String get backButtonLabel => 'شاته';
  @override
  String get expansionTileExpandedHint => 'د تړلو لپاره دوه ځله کېکاږئ';
  @override
  String get expansionTileCollapsedHint => 'د خلاصولو لپاره دوه ځله کېکاږئ';
  @override
  String get expansionTileExpandedTapHint => 'راټول کړه';
  @override
  String get expansionTileCollapsedTapHint => 'نور جزیات ښکاره کړه';
  @override
  String get expandedHint => 'تړل شوی';
  @override
  String get collapsedHint => 'خلاص شوی';
}
