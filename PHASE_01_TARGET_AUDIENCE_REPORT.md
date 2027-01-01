# Phase 1 — Target Audience Report (Final Verification)

- **الحالة:** Done — Awaiting Final Approval (لا تنفيذ على الإنتاج، لم تبدأ Phase 2)
- **تاريخ التحديث:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. ملخص ما اكتمل في Phase 1 & Completion Pass

### أ) نموذج البيانات (`primary_category_id` مقابل `is_primary`)
- تم اعتماد **`primary_category_id`** nullable على `products` (FK `nullOnDelete` + فهرس `idx_products_primary_category_id`) لأنه يضمن بنيوياً تصنيفاً أساسياً واحداً فقط لكل منتج في MySQL دون الحاجة إلى Partial Unique Index غير المدعوم في MySQL.
- تم إضافة `target_audience` (nullable، `male` / `female` / `unisex` / `unknown` / `null`) على `product_categories` و`products`.
- المنتجات والتصنيفات القديمة تبقى `null` دون تصنيف عشوائي.

### ب) `ProductAudienceResolver` + `ResolvedProductAudience`
- أولوية القيمة الصريحة للمنتج (`source = 'product'`), ثم `primary_category_id` النشط والمرفق، ثم جميع التصنيفات النشطة المرفقة (مع كشف التعارض `source = 'conflict'`), وإلا `default_unknown`.
- `unknown` الصريح يوقف الوراثة؛ `unisex` قيمة مكتملة؛ الحلقات محمية بحد عمق `30` ومجموعة `$visited`؛ التصنيفات المحذوفة ناعماً تُتجاهل.

### ج) استكمال واجهة التعديل الجماعي (`BulkAudienceToolbar`)
- تمت إضافة [BulkAudienceToolbar.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/components/products/BulkAudienceToolbar.tsx) ضمن `initHook.filterActions` في `SectionListProducts.tsx` **دون أي تعديل على `SectionListGeneric.tsx` أو `useTableResource.ts`**.
- تمرير عمود التحديد `select` عبر `useTableProducts.tsx` فقط عند تحقق صلاحية `can_edit_product` الممررة من `ProductResponse.php`.
- يدعم القيم: `male`, `female`, `unisex`, `unknown`, `""` (`null` للوراثة).
- يعرض عدد المنتجات المحددة، وحوار تأكيد `AlertDialog`، وحالات `loading / success / error`، ويعيد تحميل الجدول تلقائياً (`router.reload({ only: ['products'] })`) بعد النجاح.

### د) ترقية فلترة الجمهور (`ListProductsAction`)
- يدعم الآن الفلترة حسب **الجمهور الفعلي (Effective Target Audience)** مع Pagination دقيقة وبدون N+1 (تحميل التصنيفات النشطة مرة واحدة + جلب خفيف للمرشحين عند الحاجة فقط):
  - `target_audience=male|female|unisex|unknown` + `target_audience_mode=effective` (افتراضي)
  - `target_audience_mode=explicit` (القيمة المخزنة مباشرة على المنتج)
  - `target_audience_mode=inherited` (الموروثة فقط حيث `products.target_audience IS NULL`)
  - `target_audience=unset` أو `target_audience_scope=unset` (المنتجات غير المحددة صراحة)
  - `target_audience_scope=conflict` (المنتجات ذات تصنيفات متعارضة بلا حسم)
- جميع المعاملات مدرجة في مفتاح الـ cache.

### هـ) سلامة البيانات
- إضافة `StoreProductRequest::after()` (والموروث في `UpdateProductRequest`) لمنع تعيين `primary_category_id` غير موجود ضمن `category_ids` (أو تصنيفات المنتج الحالية عند عدم إرسال `category_ids`)، مع قيد `->whereNull('deleted_at')`.
- `UpsertProductAction` يصفّر `primary_category_id` تلقائياً إذا أُزيل من `category_ids`.
- `UpdateProductRequest` + `array_intersect_key($attributes, $data)` يحفظان الجمهور الصريح عند تحديث حقول أخرى، ويعيدان الضبط إلى `null` فقط عند إرسال الحقل صراحة كـ `null` أو `""`.

---

## 2. تشخيص مشكلة Git (`fatal: unable to write new index file`)

### نتائج الفحص الفعلي (دون أوامر مدمرة أو حذف أي ملف)
- **ملفات القفل (`.git/*.lock`):** لا يوجد (`False`).
- **مساحة التخزين على القرص `D:`:** متوفر `73.7 GB` حرة.
- **صلاحيات `.git` و`.git/index`:** طبيعية (`BUILTIN\Users: (RX,W)`، `SYSTEM/Administrators: (F)`).
- **السبب الفعلي المرصود:** وجود **79 عملية `git.exe` عالقة/متزامنة** منذ 28 ديسمبر 2026، بالإضافة إلى **4 عمليات `GitHubDesktop.exe`** قد تحتفظ بمقبض مفتوح على ملف الفهرس أو تعارض الكتابة في `.git`.

### الخطوات الآمنة المقترحة لفصل الـ Commits
1. أغلق `GitHubDesktop` وتحقق من إنهاء عمليات `git.exe` العالقة (بعد التأكد من عدم وجود عملية نشطة تريدها):
   ```powershell
   Get-Process git -ErrorAction SilentlyContinue | Stop-Process
   ```
2. **Commit 1 — الإصلاح الأمني لصلاحيات Trash (مع فصل مقطع `ProductController.php` بـ `git add -p`):**
   ```powershell
   Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk-backend"
   git add -p Modules/Shop/app/Http/Controllers/ProductController.php
   # اختر فقط المقطع الخاص بـ trash / restore / forceDelete / bulkRestore / bulkForceDelete / restoreAll / forceDeleteAll
   # ولا تضف مقطع bulkUpdateAudience (اختر 'n' له)
   git add Modules/Shop/tests/Feature/ProductTrashPermissionsTest.php
   git commit -m "fix(shop): enforce product trash permissions"
   ```
3. **Commit 2 — ميزة Target Audience (دون إدراج مخرجات `public/build` إلا إذا كان المشروع يتتبعها):**
   ```powershell
   git add Modules/Shop/app/Enums/TargetAudience.php `
           Modules/Shop/app/DTOs/ResolvedProductAudience.php `
           Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php `
           Modules/Shop/app/Http/Requests/Product/BulkUpdateProductAudienceRequest.php `
           Modules/Shop/database/migrations/2026_12_29_000001_add_target_audience_to_catalog.php `
           Modules/Shop/tests/Unit/ProductAudienceResolverTest.php `
           Modules/Shop/tests/Feature/ProductTargetAudienceFeatureTest.php `
           Modules/Shop/app/Http/Controllers/ProductController.php `
           Modules/Shop/app/Http/Responses/ProductResponse.php `
           Modules/Shop/app/Interfaces/Action/ProductsAction.php `
           Modules/Shop/app/Action/ProductsAction.php `
           Modules/Shop/app/Action/Product/ `
           Modules/Shop/app/Action/ProductCategoriesAction.php `
           Modules/Shop/app/Models/Product.php `
           Modules/Shop/app/Models/ProductCategory.php `
           Modules/Shop/app/Http/Requests/Product/StoreProductRequest.php `
           Modules/Shop/app/Http/Requests/ProductCategory/ `
           Modules/Shop/app/Transformers/Product/ `
           Modules/Shop/app/Transformers/Category/CategoryResource.php `
           Modules/Shop/routes/web.php `
           Modules/Shop/resources/assets/admin/
   git commit -m "feat(shop): implement product target audience classification"
   ```

---

## 3. نتائج الاختبارات والبناء النهائية
| الاختبار / الأمر | النتيجة | التفاصيل |
|---|---|---|
| `php vendor/bin/phpunit Modules/Shop/tests/Unit/ProductAudienceResolverTest.php Modules/Shop/tests/Feature/ProductTargetAudienceFeatureTest.php Modules/Shop/tests/Feature/ProductTrashPermissionsTest.php Modules/Shop/tests/Feature/ProductFlashSaleTest.php` | **PASS ✅** | **23 tests, 99 assertions** (`04:58.747`, Memory `96.00 MB`) |
| `npm run build` (`rwnaqk-backend`) | **PASS ✅** | **`exit code 0`**, **`5515 modules transformed`**, Wayfinder generated (`2m 7s`) |

**توزيع الاختبارات الناجحة:**
- `ProductAudienceResolverTest`: 11 اختباراً (الوراثة متعددة المستويات، `unknown` الصريح، `unisex`، الأولوية للتصنيف الأساسي، التعارض، الحلقات، التصنيفات المحذوفة ناعماً).
- `ProductTargetAudienceFeatureTest`: 5 اختبارات (الحفظ والتنظيف، صلاحيات `bulk-audience`، الموارد، فلترة `effective`/`explicit`/`inherited`/`unset`/`conflict`، حفظ القيمة عند عدم إرسال الحقل ورفض `primary_category_id` غير المرفق بـ `422`).
- `ProductTrashPermissionsTest`: 3 اختبارات (صلاحيات `view_product` و`delete_product` مع CSRF).
- `ProductFlashSaleTest`: 4 اختبارات انحدار للمنتجات والموارد.

---

## 4. المخاطر المتبقية وخطة التراجع
- **المخاطر:** عند نمو الكتالوج فوق 10,000 منتج، قد يُنصح لاحقاً بتخزين `resolved_target_audience` مفهرساً أو cache خفيف لـ IDs الفلترة الفعّالة (لا حاجة لذلك حالياً عند 1k–5k منتج).
- **ملاحظة `public/build`:** أمر `npm run build` حدّث `public/build/manifest.json` وملفات الأصول؛ يُرجى عدم إدراجها في الـ Commit الأول.
- **التراجع (Rollback):**
  ```bash
  php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_29_000001_add_target_audience_to_catalog.php
  ```
  ثم التراجع عن تعديلات الكود. لا تُفقد أي بيانات كتالوج موجودة.

---

## 5. معايير القبول النهائية
- [✓] واجهة التعديل الجماعي مكتملة في شريط أدوات جدول المنتجات دون تعديل `SectionListGeneric`.
- [✓] فلترة الجمهور الفعلي (`effective`/`explicit`/`inherited`/`unset`/`conflict`) بلا N+1 وبدقة Pagination.
- [✓] سلامة البيانات: رفض `primary_category_id` غير المرفق والمحذوف ناعماً، وحفظ القيمة عند عدم الإرسال.
- [✓] تشخيص Git موثق مع السبب الدقيق وخطوات فصل الـ Commits الآمنة.
- [✓] جميع اختبارات المرحلة والانحدار (**23/23**) وبناء **`npm run build`** نجحت.

**بانتظار اعتمادك النهائي للمرحلة الأولى قبل بدء Phase 2 — Interaction Tracking.**
