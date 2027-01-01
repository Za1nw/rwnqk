# RWNAQK — Phase 12B: Audience Management Enhancement Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل ومُتحقق منه محلياً بالكامل — **متوقف بانتظار الاعتماد قبل Phase 12C**  
**الفرع:** `feature/product-discovery`  
**القيود المطبقة:** لم يُنشأ أي جدول جديد أو نظام جمهور بديل، لم يُعدَّل أي منتج أو تصنيف فعلي في قاعدة البيانات، لم تُبدَّل علامتا المنتجين `#71` و`#73`، لم تُحذف التصنيفات الفارغة، وبقيت العلامة `#6 «خارجي»` بنوع `generic` مع جميع منتجاتها الـ `71`.

---

## 1. إعادة استخدام البنية الحالية دون ازدواجية

أُعيد استخدام المكونات المعتمدة في المشروع مباشرة دون إنشاء خدمات أو جداول موازية:

- **`TargetAudience` Enum:** المحافظة الكاملة على القيم المعتمدة (`male`, `female`, `unisex`, `unknown`, و`null` للوراثة التلقائية).
- **`ProductAudienceResolver`:** توسعة المحلل الحالي في [ProductAudienceResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php) بثلاث قدرات مجمعة خالية من `N+1`:
  1. `buildDetailedProductAudiencePayload()`: إرجاع مصدر الجمهور الكامل للمنتج (القيمة الصريحة، القيمة الفعلية، القيمة الموروثة حتى عند وجود تجاوز صريح، اسم التصنيف المُورِّث، وحالات التعارض).
  2. `resolveManyForCategories()`: حلّ الجمهور الفعلي والموروث لمجموعة تصنيفات رئيسية أو فرعية باستعلام شجرة نشطة واحد فقط (`<= 2 queries`).
  3. `previewCategoryAudienceChange()`: محاكاة للقراءة فقط لتأثير تعديل جمهور أي تصنيف (أو تصنيفه الأب) عبر كامل شجرة الوراثة متعددة المستويات باستخدام نسخ `new self` معزولة دون تلويث الكاش المشترك أو تعديل الجلسات النشطة.
- **`ProductCategoryObserver`:** تحديث [ProductCategoryObserver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Observers/ProductCategoryObserver.php) لإبطال ذاكرة `ProductContextResolver` ونسخة كاش فهرس المنتجات عند تغيّر `target_audience` أو `parent_id` أو `status` أو `deleted_at` على أي تصنيف.

---

## 2. تحسين عرض وإدارة الجمهور في نماذج وجداول الإدارة

تم توحيد عرض تفاصيل الجمهور المستهدف بالعربية والإنجليزية (`RTL/LTR` والوضع الداكن) عبر مكون مشترك [CategoryAudienceImpactDialog.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/categories/CategoryAudienceImpactDialog.tsx) (`AudienceProvenancePanel` و`AudienceTableCellBadge`):

1. **نموذج المنتجات** ([CategoriesSection.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/products/forms/CategoriesSection.tsx)):
   - عرض الإعداد الصريح الحالي (`رجالي`، `نسائي`، `للجنسين`، `غير محدد (إيقاف الوراثة)`، أو `موروث تلقائياً`).
   - عرض الجمهور الفعلي المحفوظ ومصدره واسم التصنيف الذي تم توريث الجمهور منه (`inherited_source_category_name`).
   - تنبيه بصري واضح عند وجود **تعارض تصنيفات متعددة** دون تصنيف أساسي (`source = conflict`)، أو **تعارض بين الجمهور الصريح والموروث** (`male` مقابل `female`).
   - توضيح محايد لحالة `unknown` يميّز بين غياب التحديد في السلسلة (`default_unknown` — حالة محايدة وليست خطأً) وبين التحديد الصريح بـ `unknown` لإيقاف الوراثة.
   - زر فوري **«إعادة إلى الوراثة» (`Reset to inheritance`)** يعيد القيمة إلى `null`.
2. **نموذجا التصنيفات الرئيسية والفرعية** ([CategoryDrawerForm.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/categories/CategoryDrawerForm.tsx) و[SubCategoryDrawerForm.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/sub-categories/SubCategoryDrawerForm.tsx)):
   - إضافة حقل `target_audience` الكامل إلى نموذج التصنيفات الفرعية وطلبي التحقق [StoreProductSubCategoryRequest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Requests/ProductSubCategory/StoreProductSubCategoryRequest.php) و[UpdateProductSubCategoryRequest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Requests/ProductSubCategory/UpdateProductSubCategoryRequest.php).
   - عرض لوحة مصدر الجمهور واسم التصنيف الأب المُورِّث وحالات التعارض وزر **«إعادة إلى الوراثة»** (`"" -> null`).
3. **جداول الإدارة الثلاثة** ([useProductColumns.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/hooks/products/useProductColumns.tsx)، [useCategoryColumns.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/hooks/categories/useCategoryColumns.tsx)، [useSubCategoryColumns.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/hooks/sub-categories/useSubCategoryColumns.tsx)):
   - عرض شارة الجمهور الفعلي وتحتها وصف المصدر المترجم (`محدد صراحة على المنتج`، `موروث من تصنيف أب: رجال`، `تعارض تصنيفات متعددة`، `غير محدد في السلسلة`).

---

## 3. معاينة تأثير تعديل جمهور التصنيف (Read-Only Impact Preview)

- **المسار الخلفي:** `POST products/categories/{category}/audience-impact` (`product.category.audience_impact`) في [ProductCategoryController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ProductCategoryController.php) و[web.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/routes/web.php).
- **السلوك في الواجهة:** عند تعديل جمهور أي تصنيف رئيسي أو فرعي (أو تغيير التصنيف الأب لتصنيف فرعي)، يمكن للمسؤول النقر على **«معاينة التأثير»** في أي وقت، كما تعترض الواجهة عملية الحفظ تلقائياً لعرض نافذة التأكيد قبل إرسال أي تعديل، وتعرض:
  1. الجمهور الحالي مقابل الجمهور الجديد (الصريح والفعلي).
  2. عدد التصنيفات الفرعية المتأثرة فعلياً من إجمالي الفروع التابعة، مع عدد التصنيفات الفرعية المستثناة لامتلاكها جمهوراً صريحاً.
  3. عدد المنتجات المتأثرة فعلياً عبر كامل شجرة الوراثة متعددة المستويات (وليس العد المباشر الساذج).
  4. عدد المنتجات المستثناة والمحمية بسبب وجود جمهور صريح عليها (`products.target_audience IS NOT NULL`).
  5. جدول التوزيع قبل التعديل وبعده (`male / female / unisex / unknown`) ضمن نطاق الشجرة.
  6. قائمة المنتجات التي ستنشأ فيها تعارضات محتملة (`multi_category_conflict` أو `explicit_vs_inherited_mismatch`).
- **ضمان القراءة فقط:** لا تنفذ المعاينة أي كتابة في قاعدة البيانات، ولا تغيّر ترتيب المنتجات أو جلسات الاكتشاف النشطة.

---

## 4. حماية البيانات الصريحة والصلاحيات والتدقيق المنظم

### أ. حماية القيم الصريحة
- تعديل جمهور التصنيف يحدث على سجل التصنيف المحدد فقط؛ لا يتم مطلقاً استبدال أو مسح أي `target_audience` محدد صراحة على المنتجات أو التصنيفات الفرعية، ولا يتم نسخ قيم نصية إلى جدول `products`.
- القيمة `unknown` لا تُحوَّل تلقائياً إلى `unisex` في أي مسار.

### ب. الصلاحيات (`Permissions`)
- أُضيفت الصلاحية المستقلة `view_catalog_quality` في [SyncCustomerInsightsPermissionsCommand.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Console\Commands\SyncCustomerInsightsPermissionsCommand.php) دون منحها تلقائياً للأدوار الحالية عند عدم تمرير `--role`.
- مسار المعاينة للقراءة فقط متاح لحاملي `view_catalog_quality|view_product_categories|view_product_sub_categories|edit_product_categories`، ولوحة حالة الاكتشاف/الجودة متاحة لـ `view_product|view_catalog_quality`.
- تعديل جمهور المنتج (فردياً أو جماعياً) محمي بصلاحية `edit_product`.
- تعديل جمهور التصنيف الرئيسي أو الفرعي محمي بصلاحية `edit_product_categories`.

### ج. سجل التدقيق المنظم (`Structured Audit Logging`)
- أُنشئت قناة تسجيل يومية محدودة الحجم والدوران `catalog_quality` (`storage/logs/catalog-quality.log`، احتفاظ افتراضي `30` يوماً عبر `CATALOG_QUALITY_LOG_DAYS`) في [logging.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/logging.php)، مع الخدمة [CatalogQualityAuditLogger.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CatalogQualityAuditLogger.php).
- يسجل كل تعديل جمهور (منتج فردي، تعديل جماعي للمنتجات، تصنيف رئيسي، تصنيف فرعي) الحقول: `operation_id`, `action`, `actor_id`, `entity_type`, `entity_id`, `old_values`, `new_values`, `occurred_at` دون أي بيانات شخصية للعملاء أو بريد إلكتروني أو أسرار.
- **ملاحظة معمارية صريحة:** سجلات الملفات الدوارة (`catalog_quality`) مخصصة للتدقيق التشغيلي المحدود ومراقبة التغييرات دون تضخيم MySQL، لكنها **لا تُعد بديلاً عن جدول تدقيق دائم غير قابل للتعديل في قاعدة البيانات (`Immutable DB Audit Log`)** إذا تطلب الامتثال مستقبلاً أرشيفاً دائماً قابلاً للاستعلام.

---

## 5. نتائج الاختبارات والتحقق من سلامة البيانات الفعلية

### أ. اختبارات PHPUnit (`38/38 PASS` — `302 assertions`)
تم إنشاء وتشغيل [Phase12BAudienceManagementTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/Phase12BAudienceManagementTest.php) إلى جانب 6 حزم انحدار أساسية:

| الحزمة | النتيجة | ما تم إثباته |
|---|---|---|
| `Phase12BAudienceManagementTest` | **9/9 PASS** | الوراثة متعددة المستويات وإعادة الضبط للوراثة، حماية القيم الصريحة، دقة معاينة التأثير وكونها للقراءة فقط، تجاهل التصنيفات المحذوفة (`SoftDeletes`)، عدم وجود `N+1` (`<= 2–4 queries` على 56 سجلاً)، مصفوفة صلاحيات العرض والتعديل وعدم المنح التلقائي، كشف التعارضات وسجل `catalog_quality` الخالي من PII، بقاء دعم `Generic Brand` سليماً، وعدم تأثر جلسات وترتيب الاكتشاف بالمعاينة. |
| `ProductTargetAudienceFeatureTest` | **5/5 PASS** | حفظ الجمهور والتصنيف الأساسي والتعديل الجماعي وفلترة الجمهور الفعلي. |
| `ProductAudienceResolverTest` | **11/11 PASS** | جميع قواعد الوراثة والتعارض والحلقات والحذف الناعم. |
| `GenericBrandSupportTest` | **4/4 PASS** | حيادية العلامات العامة (`generic`) ودوران `Ranking Revision`. |
| `V3AccuracyFollowUpTest` | **4/4 PASS** | دقة التوصيات السياقية V3 وعزل الجلسات والتقادم الخطي. |
| `DiscoveryPerformanceHardeningTest` | **3/3 PASS** | التزامن وأهلية الصفحة الأولى و`Global Scopes`. |
| `CustomerInsightsProfileTest` | **2/2 PASS** | عزل صلاحيات تحليلات العملاء واحترام `opt-out`. |

### ب. بناء الواجهة الأمامية
- `npm run build` داخل `rwnaqk-backend`: **`PASS` (`exit 0`، `5,521` وحدة محولة، وتوليد أنواع Wayfinder بنجاح)**.

### ج. التحقق من عدم المساس ببيانات الكتالوج الفعلية في `rwnaqk`
فُحصت قاعدة البيانات المحلية بعد اكتمال الاختبارات:
- إجمالي المنتجات النشطة: **`138`** (دون أي تعديل تلقائي).
- إجمالي التصنيفات النشطة: **`55`** (لم يُحذف أي تصنيف فارغ).
- العلامة `#6 «خارجي»`: **`brand_type = generic`** ومرتبطة بـ **`71`** منتجاً نشطاً دون مساس.
- المنتجان `#71` (`brand_id = 15`) و`#73` (`brand_id = 13`): لم يتم تبديل علامتيهما أو تعديلهما تلقائياً.
- الصلاحية `view_catalog_quality`: مسجلة في جدول `permissions` دون تعديل صلاحيات الأدوار الحالية.

---

## 6. نقطة التوقف

اكتملت **Phase 12B — Audience Management Enhancement** بالكامل وفق النطاق المعتمد.  
**النظام متوقف الآن بانتظار مراجعتك واعتمادك الصريح قبل البدء في Phase 12C.**
