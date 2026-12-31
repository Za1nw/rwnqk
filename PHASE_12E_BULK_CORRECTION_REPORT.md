# RWNAQK — Phase 12E: Individual & Bulk Catalog Correction Tools Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل ومُتحقق منه محلياً بالكامل — **متوقف بانتظار الاعتماد قبل Phase 12F**  
**القيود المطبقة:** لم يُبدأ تنفيذ **Phase 12F** أو **Phase 12G**، لم يُطبَّق أي من تصحيحات تقرير **Phase 12C** تلقائياً على قاعدة البيانات الفعلية `rwnaqk`، لم يُنشأ أي جدول جديد (إعادة استخدام `CatalogQualityAuditLogger`)، ولم يُنفَّذ أي تعديل على الإنتاج.

---

## 1. الملفات والمسارات المضافة / المعدّلة

| المكوّن | المسار | الدور |
|---|---|---|
| **خدمة التصحيح الذرية** | [CatalogQualityCorrectionService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CatalogQualityCorrectionService.php) | `preview()` للقراءة فقط + `apply()` بمعاملة `DB::transaction` و`lockForUpdate()` والتحقق من البصمة ومنع التكرار والتدقيق بعد الـ Commit. |
| **نقطتا النهاية (`Preview/Apply`)** | [CatalogQualityAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CatalogQualityAdminController.php) · [web.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/routes/web.php) | `POST products/catalog-quality/preview` (`view_catalog_quality`) و`POST products/catalog-quality/apply` (`view_catalog_quality` **+** `edit_product`). |
| **نافذة المعاينة والتنفيذ** | [CatalogQualityCorrectionDialog.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/catalog/CatalogQualityCorrectionDialog.tsx) | نافذة ثنائية الخطوات (`Configure → Preview Diff → Confirm & Apply`) بمكونات `shadcn/ui` ودعم `AR/EN` و`RTL/LTR` والوضع الداكن. |
| **شاشة جودة الكتالوج** | [catalog-quality.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/catalog-quality.tsx) | تحديد الصفوف مع تمييز واضح بين **المحددة في الصفحة الحالية** و**جميع المطابقة للفلاتر الحالية** + شريط الأدوات الجماعي + إجراءات فردية لكل صف. |
| **الترجمة (`AR/EN`)** | [product.php (AR)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php) · [product.php (EN)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php) | ترجمة جميع الإجراءات وأسباب الاستثناء ورسائل التزامن ومنع التكرار. |
| **الاختبارات** | [Phase12EBulkCorrectionTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/Phase12EBulkCorrectionTest.php) | `6` اختبارات شاملة على قاعدة اختبار معزولة (`RefreshDatabase`). |

---

## 2. الإجراءات الفردية والجماعية المدعومة (مصدر حقيقة واحد)

| الإجراء | الفردي | الجماعي | ضمانات السلامة |
|---|:---:|:---:|---|
| **`set_audience`** | ✅ | ✅ | يقبل `male | female | unisex | unknown` فقط، دون مساس بأي حقل تجاري. |
| **`reset_audience`** | ✅ | ✅ | يعيد `target_audience` إلى `NULL` للوراثة من التصنيف. |
| **`set_primary_category`** | ✅ | ✅ | يتحقق أن التصنيف نشط ومرتبط فعلياً بالمنتج (وإلا يستثني المنتج بـ `primary_category_not_attached`)، ويدعم التصفير `null`. |
| **`add_category`** | ✅ | ✅ | **غير تدميري:** يضيف التصنيف فقط دون إزالة أو استبدال التصنيفات الحالية. |
| **`remove_category`** | ✅ | ✅ | **يمنع إزالة `primary_category_id`** بـ `cannot_remove_primary_category` ما لم يطلب المسؤول صراحةً تصفيره (`clear_primary_on_remove`) أو تحديد بديل مرتبط صالح. |
| **`replace_categories`** | ✅ | ✅ | يتطلب تحذير ومعاينة صريحة، ويصفّر `primary_category_id` تلقائياً إن أُزيل التصنيف الأساسي. |
| **`clean_trashed_links`** | ✅ | ✅ | يزيل روابط التصنيفات المحذوفة ناعماً **فقط للمنتجات التي تملك تصنيفاً نشطاً بديلاً** (`no_active_replacement_category`). |
| **`set_brand`** | ✅ | ✅ | يغيّر ربط العلامة التجارية (أو يصفّره `null`) **دون تعديل نوع العلامة `generic`/`commercial`**. |
| **فتح نموذج التعديل الكامل** | ✅ | — | رابط مباشر إلى `product.products.edit`. |

---

## 3. المعاينة، حماية التزامن، منع التكرار، والتدقيق

1. **معاينة إلزامية للقراءة فقط (`POST catalog-quality/preview`):**
   - تعرض `selected_count`، `will_change_count`، `excluded_count`، `conflicts_count`، وجدول مقارنة **قبل ← بعد** (الجمهور الصريح والفعلي، التصنيف الأساسي والفعلي، العلامة التجارية)، وحالات التعارض، وسبب الاستثناء الدقيق لكل منتج مستثنى.
2. **حماية التزامن (`Optimistic Concurrency Control`):**
   - يحسب الخادم بصمة `SHA-256` لكل منتج (`id | updated_at | target_audience | primary_category_id | brand_id | sorted(category_ids)`) + `expected_checksum` شامل للعملية والمستخدم والحمولة.
   - يعيد `apply()` حساب جميع البصمات داخل **`DB::transaction()` + `lockForUpdate()`**؛ إذا تغيّر أي منتج بين المعاينة والتنفيذ، **يتراجع فوراً ويعيد `409 Conflict` (`stale_preview`)** دون كتابة أي سطر أو سجل نجاح.
3. **منع التكرار (`Idempotency Guard`):**
   - يُصدر الخادم `idempotency_key` مع كل معاينة ويحجزه عبر `Cache::add(..., 600s)`؛ أي ضغط مزدوج أو إعادة إرسال يُرفض بـ **`409 duplicate_operation`** (ويُحرَّر القفل تلقائياً إذا تراجعت المعاملة).
4. **حماية الحقول التجارية والبيانات:**
   - لا يُلمس `min_price`, `max_price`, `cost_price`, `stock_qty`, `slug`, `name`, `description`, المتغيرات، الصور، أو نوع العلامة `brand_type`.
5. **سجل التعديلات (`CatalogQualityAuditLogger`):**
   - تُسجَّل القيود (`operation_id`, `actor_id`, `action`, `entity_id`, `old_values`, `new_values`, `occurred_at`) **حصراً بعد نجاح الـ Commit** (`0` قيود عند التراجع)، دون بيانات شخصية أو أسرار، وبنفس سياسة الاحتفاظ الحالية (`30` يوماً) دون جدول Audit Log جديد.
6. **التكامل مع V3 وإبطال الكاش:**
   - بعد الـ Commit يُستدعى `Product::bumpCacheVersion('index')` و`ProductContextResolver::clearCache()`.
   - الجلسات النشطة في `product_discovery_sessions` تبقى **دون مساس** (استمرار `Cursor Pagination` بنفس الترتيب)، بينما تقرأ الجلسات الجديدة البيانات المصححة، ولا تتغير اهتمامات العملاء التاريخية أو معادلات الترتيب.

---

## 4. الصلاحيات (`Server-side Enforcement`)

| المسار | الصلاحية المطلوبة على الخادم |
|---|---|
| `GET products/catalog-quality` | `view_catalog_quality` |
| `POST products/catalog-quality/preview` | `view_catalog_quality` |
| `POST products/catalog-quality/apply` | **`view_catalog_quality` + `edit_product`** |

---

## 5. نتائج الاختبارات والبناء والتحقق من سلامة البيانات

- **PHPUnit:** **`28 / 28 PASS` (`337 assertions`)**:
  - `Phase12EBulkCorrectionTest`: **6/6 PASS** (صلاحيات الخادم الصارمة، تعديل/إعادة ضبط الجمهور وحماية الحقول التجارية، `add_category` غير التدميري وحماية إزالة التصنيف الأساسي و`replace_categories`، `clean_trashed_links` بوجود بديل نشط، `stale_preview` + `duplicate_operation` + عدم التسجيل عند التراجع، بقاء `Generic Brand` والتحديد بالفلاتر واستقرار جلسات الاكتشاف النشطة).
  - `Phase12DCatalogQualityDashboardTest`: **4/4 PASS**.
  - `Phase12BAudienceManagementTest`: **9/9 PASS**.
  - `ProductTargetAudienceFeatureTest`: **5/5 PASS**.
  - `GenericBrandSupportTest`: **4/4 PASS**.
- **بناء الواجهة الأمامية:** `npm run build` نجح بالكامل (`exit 0`، **`5,524` modules transformed**).
- **سلامة قاعدة البيانات الفعلية `rwnaqk`:** **`138`** منتجاً نشطاً (جميعها `target_audience IS NULL` لم يُكتب عليها شيء)، **`55`** تصنيفاً نشطاً، العلامة `#6 «خارجي»` **`generic`** مع **`71`** منتجاً، المنتجان **`#71` (`brand_id=15`)** و**`#73` (`brand_id=13`)**، والمنتج **`#85`** (`0` روابط) — **صفر تعديل تلقائي.**

*(ملاحظة: في الاختبار `stale_preview_duplicate_idempotency_and_audit_log_safety`، فشل التشغيل الأول فقط بسبب التقاط سجل إنشاء منتج الاختبار من `UpsertProductAction`؛ تم التحقق من محتوى السجل وتنظيفه بعد تهيئة بيانات الاختبار، ونجح الاختبار بالكامل.)*

---

## 6. نقطة التوقف

اكتملت **Phase 12E — Individual & Bulk Catalog Correction Tools** محلياً بالكامل.  
**أتوقف هنا بانتظار مراجعتك واعتمادك قبل البدء في Phase 12F أو تطبيق أي من تصحيحات Phase 12C الفعلية.**
