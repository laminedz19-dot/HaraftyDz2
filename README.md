# HaraftyDz2

تطبيق موحّد للحرفيين والزبائن في الجزائر مع لوحة إشراف، مبني باستخدام Flutter وSupabase.

## الوضع الحالي

هذا أول هيكل للتطبيق وليس إصداراً نهائياً. يحتوي على:
- تهيئة Supabase باستعمال Project URL وPublishable Key عبر متغيرات البناء.
- تسجيل الدخول برقم الهاتف (SMS) وGoogle OAuth.
- تحديد دور المستخدم من جدول user_roles.
- دليل الحرفيين مع البحث بالاسم والتصفية حسب الولاية والبلدية.
- بداية مساحة الحرفي ولوحة الإدارة وقراءة مؤشرات الإدارة.
- العربية والفرنسية ودعم RTL/LTR.
- GitHub Actions للتحليل والاختبارات وبناء APK.

## التشغيل

لا تضع مفتاح service_role داخل تطبيق Flutter. استخدم Publishable Key فقط مع سياسات RLS.

```bash
flutter create . --platforms=android,ios --project-name haraftydz2 --org dz.harafty
flutter pub get
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_PUBLISHABLE_KEY=YOUR_PUBLISHABLE_KEY
```

مرّر المتغيرين نفسيهما إلى أمر بناء APK. لا ترفع مفاتيح سرية إلى GitHub.

## إعداد المصادقة

في Supabase Auth:
1. فعّل Phone provider واضبط مزود SMS.
2. فعّل Google OAuth وأدخل بيانات OAuth في إعدادات Supabase.
3. أضف رابط إعادة التوجيه haraftydz://login-callback/ إلى Redirect URLs.
4. أضف deep links الأصلية إلى Android وiOS قبل الإصدار.

## قاعدة البيانات

المشروع المستعمل هو dotmoiorzpowzwlyapbr. يحتوي حالياً على جداول الولايات والبلديات والأدوار وملفات الحرفيين والخدمات والاشتراكات والإشعارات، إضافة إلى View دليل الحرفيين ومؤشرات الإدارة.

توجد تغييرات نُفذت مباشرة على المشروع المستضاف ولم تُحوّل بعد إلى migrations موثقة. لا تعتبر مجلد قاعدة البيانات جاهزاً لإعادة إنشاء المشروع من الصفر؛ يجب التقاط migration ومراجعتها قبل الإنتاج.

## ما لم يكتمل

- إعداد Google OAuth ومزود SMS وروابط deep links.
- نماذج ملف الحرفي والخدمات ومعرض الصور والفيديو.
- رفع وصل الدفع ومراجعة الطلبات من لوحة المشرف.
- إدارة الخطط وطرق الدفع والأسعار.
- الإشعارات والإحصائيات وربط Edge Functions.
- سياسة الخصوصية وشروط الاستخدام وطلب حذف الحساب.
- اختبارات RLS والتكامل والاختبار الفعلي على Android وiOS.

هذا الفرع يمثل أساساً أولياً فقط، وليس تطبيقاً جاهزاً للنشر.
