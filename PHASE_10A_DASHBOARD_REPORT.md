# PHASE 10A — Dashboard Localization & Usability Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتملة محلياً — جاهزة للمراجعة واعتماد البدء في **Phase 10B**.  
**القيود:** لم تُعدَّل أي خوارزميات ترتيب أو أوزان أو قاعدة بيانات أو إعدادات إنتاج، ولم تُضف أي مكتبات خارجية جديدة.

---

## 1. الملفات المعدّلة

1. **[DiscoveryAdminStatusController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php)**
   - دعم فلتر الفترة الزمنية `?period=1|7|30` (الافتراضي `30`) **للمؤشرات اليومية المجمعة فقط** (`product_daily_metrics`) دون تطبيقه على العدادات اللحظية.
   - إضافة البيانات الفعلية من قاعدة البيانات:
     - `period`: `{ days, from_date, to_date }`
     - `engagement_totals`: `impressions`, `views`, `engaged_views`, `favorites_added`, `favorites_removed`, `cart_added`, `cart_removed`, `purchased_qty`, `reversed_qty`
     - `daily_trend`: سلسلة زمنية يومية مجمّعة للرسوم البيانية
     - `top_categories`: أعلى 6 تصنيفات أساسية حسب المشاهدات والمشاهدات المطولة (استعلام مجمّع واحد دون N+1)
     - `exposure`: عدد المنتجات النشطة دون حد الظهور (`low_exposure_max_impressions`)
   - الحفاظ الكامل على الحقول السابقة (`flags`, `ranking`, `backlog`, `sessions`, `personalization`) وصلاحية `view_product`.

2. **[discovery-status.tsx](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/resources/assets/admin/pages/discovery-status.tsx)**
   - إعادة بناء الواجهة بالكامل باستخدام **مكونات shadcn/ui الموجودة فعلياً في المشروع**:
     - `Tabs`, `TabsList`, `TabsTrigger`, `TabsContent`: تبويبان (**نظرة عامة** | **صحة النظام**).
     - `Card`, `CardHeader`, `CardTitle`, `CardDescription`, `CardContent`: بطاقات KPI متجاوبة.
     - `Progress`: شريط تغطية الترتيب وأوزان العوامل.
     - `ChartContainer`, `ChartTooltip`, `ChartTooltipContent` (Recharts):
       - **AreaChart**: اتجاه التفاعلات اليومي (`impressions`, `views`, `engaged_views`).
       - **BarChart**: أكثر التصنيفات تفاعلاً (`views`, `engaged_views`).
     - `Table`, `TableHeader`, `TableRow`, `TableHead`, `TableBody`, `TableCell`: جدول تفصيل التصنيفات مع حالة فارغة صريحة.
     - `Alert`, `AlertTitle`, `AlertDescription`: توضيح صادق بأن قائمة نشاط العملاء الفردي تُفَعّل في Phase 10B/10C دون أرقام وهمية.
     - `Badge`, `Button`: مفاتيح التفعيل وفلتر الفترة (اليوم / آخر 7 أيام / آخر 30 يوماً).
   - دعم RTL/LTR وتنسيق الأرقام حسب لغة الواجهة (`ar-YE` / `en-US`) والوضع الداكن التلقائي عبر متغيرات `--chart-1/2/3`.

3. **الترجمات الكاملة (AR/EN):**
   - [Modules/Shop/lang/ar/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/ar/product.php)
   - [Modules/Shop/lang/en/product.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/lang/en/product.php)

---

## 2. نتائج التحقق الفعلي

- **فحص PHP Syntax (`php -l`):**
  - `DiscoveryAdminStatusController.php`: `No syntax errors detected`
  - `lang/ar/product.php`: `No syntax errors detected`
  - `lang/en/product.php`: `No syntax errors detected`
- **بناء واجهة الإدارة (`npm run build`):**
  - **`exit code 0`** — `5517 modules transformed`، اكتمل في **`1m 8s`**، متضمناً `ChartContainer` و`AreaChart` و`BarChart` و`Tabs` و`Progress` و`Table`.

---

## 3. الخطوة التالية (بانتظار اعتمادك)

**Phase 10B — Aggregation-first Customer Engagement:**
1. إنشاء جدول `customer_daily_engagement` بمفتاح `(customer_id, metric_date)` واحتفاظ **30 يوماً**.
2. تحديثه ذرياً داخل `DiscoveryBatchAggregatorService` و`DiscoveryBusinessEventRecorder` دون مضاعفة أو أرشفة خام.
3. سد فجوة حذف الحساب في `PurgeEphemeralCustomerDataStage` لحذف `customer_interest_profiles` و`customer_daily_engagement` والجلسات.
