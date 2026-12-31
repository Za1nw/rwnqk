# RWNAQK — Phase 12D: Catalog Data Quality Dashboard Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل ومُتحقق منه محلياً بالكامل — **متوقف بانتظار الاعتماد قبل Phase 12E**  
**النطاق:** لوحة عرض ومراجعة جودة بيانات الكتالوج **للقراءة فقط (Read-Only)** مع روابط لنماذج التعديل الحالية ومعاينة تأثير تعديل جمهور التصنيف من Phase 12B. لم يُبدأ تنفيذ **Phase 12E** أو **Phase 12F**، ولم يُعدَّل أي منتج أو تصنيف أو علامة تجارية فعلية.

---

## 1. الملفات والتكامل المنفَّذ

| المكوّن | المسار | الدور |
|---|---|---|
| **المتحكم الخلفي** | [CatalogQualityAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CatalogQualityAdminController.php) | لوحة جودة للقراءة فقط، تعيد استخدام `ProductAudienceResolver` و`ProductContextResolver` باستعلامات مجمعة خالية من `N+1` و**صفر معرفات ثابتة**. |
| **المسار (`Route`)** | [web.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/routes/web.php) | `GET products/catalog-quality` باسم `product.products.catalog_quality.index` محمي بـ `PermissionMiddleware:view_catalog_quality`. |
| **القائمة الجانبية** | [config.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/config/config.php) + `menu_items #50` | عنصر **«جودة بيانات الكتالوج»** (`Catalog Data Quality`) تحت قائمة «المنتجات» بأيقونة `ShieldCheck` مرتبط حصراً بصلاحية `view_catalog_quality`. |
| **الواجهة (`Inertia/React`)** | [catalog-quality.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/catalog-quality.tsx) | 5 تبويبات كاملة بمكونات `shadcn/ui` وهوية رونقك، مع دعم `AR/EN` و`RTL/LTR` والوضع الداكن والأرقام اللاتينية `en-US` `dir="ltr"`. |
| **الترجمة (`AR/EN`)** | [menu.php (AR)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/MenuBuilder/lang/ar/menu.php) · [menu.php (EN)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/MenuBuilder/lang/en/menu.php) · [product.php (AR)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php) · [product.php (EN)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php) | ترجمة كاملة لجميع المؤشرات والتبويبات والفلاتر وحالات التعارض. |
| **الاختبارات** | [Phase12DCatalogQualityDashboardTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/Phase12DCatalogQualityDashboardTest.php) | تغطية الصلاحيات ودقة المؤشرات والفلاتر والترقيم وعدم وجود قيم ثابتة أو تعديلات جانبية. |

---

## 2. التبويبات الخمسة والمؤشرات الفعلية

1. **نظرة عامة (`Overview`):**
   - البطاقات الرئيسية: إجمالي المنتجات النشطة، نسبة تغطية الجمهور، `unknown` (`male / female / unisex` في سطر فرعي)، منتجات دون تصنيف فعال، منتجات مرتبطة بتصنيفات محذوفة، التصنيفات الملتبسة، المرشحة لمراجعة التصنيف، تعارضات الجمهور.
   - رسم شريطي لتوزيع الجمهور الفعلي + قائمة أكثر التصنيفات احتواءً على منتجات بلا جمهور محدد (قابلة للنقر للانتقال مباشرةً لجدول المنتجات مفلترًا).
   - **تمييز معلوماتي واضح:** العلامات العامة (`generic`) والتصنيفات الفارغة والمنتجات متعددة التصنيفات معروضة كمعلومات فقط **وليست محسوبة كأخطاء**.
2. **مراجعة المنتجات (`Product Review`):**
   - عرض الصورة الفعلية (أو أيقونة بديلة آمنة عند غياب الصورة أو فشل تحميلها)، الاسم والمعرف، العلامة التجارية (مع شارة محايدة لـ `generic`)، التصنيفات الحالية والمحذوفة ناعماً، التصنيف الأساسي والفعلي، الجمهور الصريح والموروث والفعلي، المشاكل المكتشفة ديناميكياً، وموضع التصحيح المقترح مع توضيح صريح أنه **«مراجعة يدوية (Phase 12F لاحقاً)»** وشارة **`كشف قاعدي فعلي`**, وزر **«فتح تعديل المنتج»** (`product.products.edit`).
   - يدعم البحث (بالاسم أو الرابط `slug` أو المعرف)، والفلاتر (`issue`, `audience`, `category_id`, `brand_id` شاملاً `unbranded`)، والترتيب (`issues_desc`, `id_asc`, `id_desc`, `name_asc`, `audience_asc`)، والترقيم **`Server-side Pagination`** (`15` صفاً افتراضياً).
3. **جودة التصنيفات (`Category Quality`):**
   - شجرة التصنيفات النشطة بالكامل (`55` تصنيفاً) بإزاحة بصرية هرمية، تعرض الجمهور الصريح والموروث والفعلي واسم التصنيف المُورِّث، وعدد المنتجات المباشرة ومنتجات الفروع وعدد المنتجات غير المحددة وحالات التعارض وشارة «فارغ (معلوماتي)».
   - لكل تصنيف قائمة **«معاينة التأثير»** تستدعي مباشرةً نافذة **`CategoryAudienceImpactDialog`** (وضع `preview` للقراءة فقط **بدون زر حفظ**) من Phase 12B، إضافة لرابط فتح إدارة التصنيف.
4. **الجمهور المستهدف (`Target Audience`):**
   - نسبة التغطية الكلية، وتوزيع `male / female / unisex / unknown`، وتفصيل مصادر الجمهور الفعلي (`product`, `primary_category`, `category`, `category_ancestor`, `conflict`, `default_unknown`)، وعدادا `multi_category_conflict` و`explicit_vs_inherited_mismatch`.
5. **مراجعة العلامات التجارية (`Brand Review`):**
   - ملخص `commercial` (`33`) مقابل `generic` (`1` محايدة مع `71` منتجاً — **ليست خطأً**) مقابل منتجات بلا علامة (`NULL = 2`).
   - جدول العلامات النشطة مع عدد المنتجات النشطة وعدد `unknown` وعدد المنتجات دون تصنيف فعال وزر عرض منتجات كل علامة.

---

## 3. ملاحظة تقنية مرصودة أثناء التحقق

- تم اكتشاف وتصحيح خطأ عمود `sku`: جدول `products` لا يحتوي على عمود `sku` مباشرةً (يوجد `slug` على `products` بينما `sku` على جدول المتغيرات)، فتم استخدام `slug` في الاستعلام والبحث بالمتحكم [CatalogQualityAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CatalogQualityAdminController.php).

---

## 4. نتائج قياس الأداء (`138` MySQL فعلي + `1k / 5k / 10k` معزولة)

- **الاستراتيجية:** 4 استعلامات `toBase()` مجمعة للتصنيفات والعلامات والمنتجات والروابط + حلّ في الذاكرة عبر `ProductAudienceResolver` و`ProductContextResolver` + تحميل صور `media` للصفحة الحالية فقط (`<= 15` عنصراً).
- **عدد الاستعلامات:** **`6` استعلامات ثابتة في جميع الأحجام (`ZERO N+1!`)**.

| البيئة والحجم | الاستعلامات | `p50` | `p95` | `max` | ذروة الذاكرة |
|---|---:|---:|---:|---:|---:|
| **MySQL `rwnaqk` الفعلي (`138` منتجاً / `55` تصنيفاً)** | **`6`** | **`52.72 ms`** | **`60.63 ms`** | `61.24 ms` | `60 MB` |
| **SQLite `:memory:` اصطناعية (`1,000` منتج)** | **`6`** | **`87.34 ms`** | **`94.41 ms`** | `114.10 ms` | `68 MB` |
| **SQLite `:memory:` اصطناعية (`5,000` منتج)** | **`6`** | **`356.36 ms`** | **`403.11 ms`** | `548.56 ms` | `94 MB` |
| **SQLite `:memory:` اصطناعية (`10,000` منتج)** | **`6`** | **`1,108.14 ms`** | **`1,240.84 ms`** | `1,579.71 ms` | `126 MB` |

> **مطابقة الأرقام الفعلية على `rwnaqk` (`138` منتجاً):** `33` معروف (`23.9%` — `6 male`, `27 female`), `105 unknown` (`76.1%`), `1` دون تصنيف فعال، `8` مرتبطة بتصنيفات محذوفة، `8` مرتبطة بتصنيف أب فقط، `2` بلا علامة، `71` تحت العلامة العامة `#6 خارجي`، `118` متعددة التصنيفات، `55` تصنيفاً نشطاً (`2` صريحة، `18` فارغة)، `34` علامة (`33 commercial`, `1 generic`).

*(ملاحظة: قياسات `1k/5k/10k` أُجريت على قاعدة `SQLite :memory:` معزولة لتجنب إدخال صفوف اختبارية إلى `rwnaqk`؛ ستُعاد على `MySQL/InnoDB` المعزول في Staging قبل الإطلاق إن تجاوز الكتالوج 5,000 منتج.)*

---

## 5. نتائج الاختبارات وبناء الواجهة الأمامية والتحقق من سلامة البيانات

- **PHPUnit:** **`22 / 22 PASS` (`255 assertions`)**:
  - `Phase12DCatalogQualityDashboardTest`: **4/4 PASS** (الصلاحيات، دقة المؤشرات والحيادية وصفر تعديل، البحث/الفلاتر/الترتيب/`Pagination`، غياب المعرفات الثابتة واكتمال الترجمة `AR/EN`).
  - `Phase12BAudienceManagementTest`: **9/9 PASS**.
  - `ProductTargetAudienceFeatureTest`: **5/5 PASS**.
  - `GenericBrandSupportTest`: **4/4 PASS**.
- **بناء الواجهة الأمامية:** `npm run build` نجح بالكامل (`exit 0`، **`5,523` modules transformed**).
- **المراجعة البصرية المحلية (RTL/LTR وDark Mode):** `catalog-quality.tsx` يستخدم `useDirection()` و`paddingInlineStart` ومفاتيح الأيقونات المنعكسة للاتجاه وأنماط `shadcn/ui` الداكنة/الفاتحة نفسها المعتمدة في `discovery-status.tsx`. *ملاحظة: لم يُنفذ فحص بصري عبر متصفح آلي حي في هذه الخطوة — يُوصى بمراجعة الصفحة سريعاً بعد فتحها بحساب يملك صلاحية `view_catalog_quality`.*
- **سلامة بيانات الكتالوج الفعلية (`rwnaqk`):** **`138`** منتجاً نشطاً، **`55`** تصنيفاً نشطاً، العلامة `#6 «خارجي»` **`generic`** بـ **`71`** منتجاً، المنتجان **`#71` (`brand_id=15`)** و**`#73` (`brand_id=13`)** دون تبديل، والمنتج **`#85`** (`0` روابط) — **صفر تعديل تلقائي.**

---

## 6. نقطة التوقف

اكتملت **Phase 12D — Catalog Data Quality Dashboard** محلياً بالكامل.  
**أتوقف هنا بانتظار مراجعتك واعتمادك قبل البدء في Phase 12E (أدوات التصحيح الفردي والجماعي) أو تنفيذ أي من التصحيحات المعتمدة من Phase 12C.**
