# ASM المحاسب العربي 2026 — عملاق التجارة وإدارة الأعمال (ASM Commerce OS)

تطبيق تخطيط موارد المؤسسات والمحاسبة الشامل **Offline-first** بتقنية **Flutter + SQLite**، يدعم العربية **RTL** والإنجليزية **LTR** ووضع الهاتف والكمبيوتر.

## البناء التلقائي عبر GitHub Actions
1. ارفع ملفات المشروع إلى مستودع GitHub (في جذر المستودع).
2. يعمل ملف `.github/workflows/build.yml` تلقائيًا عند `push` أو `workflow_dispatch`.
3. يقوم الـ Workflow بتوليد ملفات Android (`flutter create --platforms=android .`)، حذف مجلد `test`، ضبط الصلاحيات، وبناء ملف `app-release.apk` ورفعه كـ Artifact باسم `asm-arabic-accountant-apk`.
