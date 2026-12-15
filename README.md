# رِفْق — نسخة أولى (نواة اختبار الحفظ)

## البناء
ارفع محتويات المجلد إلى GitHub (بحيث يكون codemagic.yaml في الجذر)، ثم اختر في Codemagic ملف codemagic.yaml.
محلياً: `flutter create --platforms=android --org com.rifq . && python3 tool/patch_android.py && flutter build apk --release`

## حالة التحقق
لم يُشغَّل flutter pub get / analyze / test / build على هذا المشروع؛ أول تشغيل سيكون في Codemagic.

## المتوفر
114 سورة (6236 آية)، اختيار مجموعة آيات، صفحة بيضاء ثابتة التخطيط، إظهار كلمة أو آية، نتيجة محفوظة، وضع ليلي.

## حدود مهمة
- النموذج: FastConformer للقرآن، NPL-1.1 (استخدام مجاني غير تجاري)، يُنزَّل وقت البناء بواسطة tool/get_model.sh.
- انظر TEST_REPORT.md. تحقق من المنطق دون Flutter: dart run tool/check.dart
- التخطيط ليس صفحات مصحف المدينة (604)، بل نص متصل ثابت المواضع.
- ليست متوفرة: الصفحات والأجزاء والأحزاب، التفسير، التجويد، المعلم الذكي، مشغل القراء، المراجعة المتباعدة، الإحصائيات، SQLite، البحث في الآيات، الشعار.
- راجع النص على مصحف معتمد قبل النشر.

## التراخيص
- النص: حزمة quran-json 3.1.2 (CC BY-SA 4.0)، https://github.com/risan/quran-json
- الخط: Amiri Quran (OFL)، assets/fonts/OFL.txt

## تحديث: المصحف بالصفحات
- النص: Tanzil Uthmani (https://tanzil.net)، دون تعديل. أحكام التجويد: cpfair/quran-tajweed (CC BY 4.0). أرقام الصفحات والأجزاء: quran-meta.
- سماع التجويد بالصوت غير مضمّن بعد.

## التجويد (تجريبي)
HisnLabs Tajweed v2 (Apache-2.0) وقواعد مختصرة من imam.py. ربط ONNX من gtbluesky/onnxruntime_flutter (MIT). قد يخطئ ولا يغني عن معلم.
