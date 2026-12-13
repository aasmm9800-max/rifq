# تقرير الاختبار (Linux، ليس هاتفاً)
- tool/check.dart: ‏10/10. و dart analyze للمطابقة والمقطّع والأدوات: بلا مشاكل.
- ملفات النموذج: الأسماء وSHA256 مطابقة لبصمات إصدار GitHub.
- النموذج يعمل عبر sherpa-onnx 2.0.4 (Python)، لا من داخل التطبيق.
- لم تُشغَّل: flutter pub get، flutter analyze، flutter test، flutter build apk (المستودعات اللازمة محجوبة).
- engine.dart وواجهة sherpa/record لم تخضع لتحليل الأنواع.

## كود Dart للمقطّع والمطابقة على تسجيل يس 1-5 (12 كلمة) ونسخ معدلة منه
- yasin :  correct 12, skipped 0, uncertain 0, repeats 0, unmatched 0, cursor 12/12 
- yasin_pause3s :  correct 11, skipped 0, uncertain 1, repeats 0, unmatched 1, cursor 12/12 
- yasin_quiet_x0.2 :  correct 1, skipped 0, uncertain 0, repeats 0, unmatched 3, cursor 1/12 
- yasin_noise :  correct 11, skipped 0, uncertain 1, repeats 0, unmatched 2, cursor 12/12 
- yasin_repeat :  correct 12, skipped 0, uncertain 0, repeats 2, unmatched 2, cursor 12/12 
- yasin_cut_middle :  correct 7, skipped 4, uncertain 1, repeats 0, unmatched 2, cursor 12/12 
- tlog :  correct 0, skipped 0, uncertain 0, repeats 0, unmatched 0, cursor 0/1 

tlog: ملف شبه صامت فلا ينتج مقاطع. cut_middle: حُذف جزء من الصوت عمداً.
الإعدادات ضُبطت على هذا التسجيل نفسه، فليست دليلاً على دقة عامة. التلاوة الخافتة تفشل.
