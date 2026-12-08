import 'package:flutter/material.dart';

/// ===============================================================
///  HAR SCHOOL KE LIYE SIRF YE FILE BADLEIN
/// ===============================================================
class AppConfig {
  /// Phone par app ka naam (icon ke neeche) — codemagic build mein bhi yahi jata hai
  static const String appName = 'OM School';

  /// School ki website ka API link. Aakhir mein "/" zaroor lagayein.
  /// Example: https://rbinter.in/school-erp/api/
  static const String apiBase = 'https://veteran-lightslategray-grasshopper-60.hostingersite.com/school-erp/api/';

  /// Login se pehle dikhne wala color. Login ke baad school ki website
  /// ke theme ka color apne aap lag jata hai.
  static const Color fallbackColor = Color(0xFF1F3B30);
}