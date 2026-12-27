import 'package:flutter/widgets.dart';

class AppText {
  static bool isFrench(BuildContext context) =>
      Localizations.localeOf(context).languageCode == 'fr';

  static String get(BuildContext context, String ar, String fr) =>
      isFrench(context) ? fr : ar;
}
