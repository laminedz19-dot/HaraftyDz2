# حرفتي DZ

تطبيق Flutter جديد لدليل الحرفيين والخدمات في الجزائر.

## حالة إعادة البناء
- بدأ المشروع من هيكل Flutter نظيف.
- Android هو هدف التحقق الأول.
- سيتم إعادة إضافة الميزات تدريجياً بعد نجاح البناء الأساسي.
- لا يحتوي هذا الفرع على أي تغييرات في قاعدة البيانات أو بيانات Supabase.

## البناء المحلي
يتطلب Flutter stable وAndroid SDK:

```bash
flutter pub get
flutter create --platforms=android,ios --org dz.harafty --project-name haraftydz2 .
flutter build apk --debug
```

معرّف Android المستهدف: `dz.harafty.haraftydz2`.
