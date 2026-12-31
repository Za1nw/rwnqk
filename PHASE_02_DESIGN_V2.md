# Phase 2 — Aggregation-First Interaction Tracking (Design v2.0)

**الحالة:** Awaiting Approval (تصميم فقط — لم تُعدَّل أي ملفات مصدرية ولم تُنشأ Migrations بعد)  
**المرجع:** `RWNAQK_Product_Discovery_Implementation_Plan_v2.md` (V2.0 — Aggregation-First Architecture)

---

## 1. مراجعة حالة المستودع (`rwnaqk-backend`) وتقارير المراحل السابقة
- **الفرع الحالي:** `feature/product-discovery`
- **حالة Git:** شجرة العمل **نظيفة تماماً (`git status -s` فارغ)**.
- **آخر Commit:** `0b84acb feat(shop): implement product target audience system`
  - **ملاحظة شفافة:** التغييرات السابقة (ميزة `Target Audience` + إصلاح صلاحيات `Trash` في `ProductController.php`) حُفظت في **Commit واحد (`0b84acb`)** بدلاً من فصلها إلى اثنين. لا يُنصح بإعادة كتابة التاريخ (`rebase`/`reset`) إذا كان الفرع مشتركاً؛ إذا كنت ترغب بالفصل يمكنك تأكيد ذلك لاحقاً، وإلا نعتمد `0b84acb` كنقطة أساس نظيفة.
  - **ملاحظة بيئية:** ما تزال هناك **87 عملية `git.exe`** في الخلفية؛ لم أُنهِ أي عملية.
- **حالة Phase 1:** محفوظة بالكامل ولا يُعاد تنفيذها.

---

## 2. الجداول والخدمات الحالية القابلة لإعادة الاستخدام
| المكون الحالي | المسار | دوره في Phase 2 (V2.0) |
|---|---|---|
| `cloudflare_queue_executions` | `database/migrations/2026_12_28_000001_create_cloudflare_queue_tables.php:16-36` | منع التكرار على مستوى **الـ Job** (`UNIQUE(job_id)` + CAS lease) في Phase 3. لا يُغني عن منع التكرار على مستوى **الدفعة (`batch_id`)**. |
| `cloudflare_queue_outbox` | نفس الملف `:38-54` | صندوق إرسال متين عند فشل نشر مهمة تجميع دفعة (`UNIQUE(uuid)`). يُنشر فيه **معرّف الدفعة فقط (`batch_id`)** وليس الـ payload ولا أحداث مفردة. |
| `QueueIdempotencyService` | `app/Queue/Cloudflare/QueueIdempotencyService.php` | إعادة استخدام آلية `claim_token` و`lease_expires_at` كما هي. |
| `WishlistApiController` | `Modules/Shop/app/Http/Controllers/Api/WishlistApiController.php` | المصدر التجاري الموثوق لأحداث `product_favorited` / `product_unfavorited`. |
| `OrderWorkflowService` + `order_fulfillment_items` | `Modules/Shop/app/Services/OrderWorkflowService.php` | المصدر التجاري الموثوق لـ `product_purchased` / `product_purchase_reversed` (ربط بكمية التسليم والإرجاع وليس إنشاء الطلب). |
| `GuestTokenStorage` + `X-Guest-Token` | `rwnaqk_frontend/lib/modules/wishlist/data/guest_token_storage.dart` | يُعاد استخدامه مع عدم دمجه تلقائياً عند login دون سياسة صريحة، وعدم تعديل `guest_token` التجاري. |
| `customers.user_setting` (JSON) | `Modules/Customer/database/migrations/2026_12_07_000001_create_customers_table.php` | تخزين تفضيل `personalization_opt_out` دون إضافة عمود جديد. |

**ما لا نستخدمه في V2.0:**
- لا جدول `product_interaction_events` (أرشيف أحداث خام 30 يوماً — **ملغى**).
- لا Firestore، لا Firebase Analytics كمصدر ترتيب، لا Redis إلزامي، لا خدمات خارجية جديدة.

---

## 3. التصميم التنفيذي المحدّث لـ Phase 2 (Aggregation-First)

### أ) جدول الدفعات المؤقت (`discovery_event_batches`)
جدول واحد مؤقت لتخزين **دفعة مضغوطة واحدة** قبل الـ HTTP ACK (وليس صفاً لكل مشاهدة/ظهور):

| العمود | النوع | ملاحظات |
|---|---|---|
| `id` | `BIGINT UNSIGNED PK` | |
| `principal_scope` | `VARCHAR(80)` NOT NULL | `customer:<id>` أو `guest:<hash>` (SHA-256 مختصر، لا PII خام ولا tokens) |
| `batch_id` | `CHAR(36)` (UUID) NOT NULL | مولّد على العميل وثابت عبر retries |
| `schema_version` | `TINYINT UNSIGNED` default 1 | للتطور الآمن لاحقاً |
| `payload_hash` | `CHAR(64)` (SHA-256) NOT NULL | hash canonical مربوط بالمالك؛ رفض نفس `batch_id` بمحتوى مختلف (`409 Conflict`) |
| `payload` | `MEDIUMTEXT` NULL | يُفرّغ (`NULL`) بعد اكتمال المعالجة + 24–72 ساعة؛ حد أقصى 32 KiB عند القبول |
| `event_count` | `SMALLINT UNSIGNED` NOT NULL | حد أقصى 50 حدثاً بالدفعة |
| `status` | `VARCHAR(16)` NOT NULL | `pending` / `processing` / `applied` / `failed` |
| `attempts` | `TINYINT UNSIGNED` default 0 | |
| `received_at` | `TIMESTAMP` (UTC) NOT NULL | من الخادم دائماً |
| `next_retry_at` | `TIMESTAMP` (UTC) NULL | |
| `completed_at` | `TIMESTAMP` (UTC) NULL | وقت Commit التجميع |
| `payload_purged_at` | `TIMESTAMP` (UTC) NULL | وقت تفريغ `payload` مع إبقاء الـ receipt |
| `expires_at` | `TIMESTAMP` (UTC) NOT NULL | نهاية نافذة `compact receipt` (مقترح 7 أيام) |

**الفهارس:**
- `UNIQUE (principal_scope, batch_id)` (`ux_deb_scope_batch`) — منع تكرار الدفعة.
- `INDEX (status, next_retry_at, id)` (`idx_deb_status_retry`) — جلب الدفعات المطلوب تجميعها دون full scan.
- `INDEX (status, completed_at)` (`idx_deb_purge_payload`) — تفريغ `payload` للدفعات المطبقة على دفعات صغيرة.
- `INDEX (expires_at)` (`idx_deb_expires_at`) — تنظيف الـ receipts المنتهية على دفعات صغيرة.

### ب) جدول المؤشرات اليومية المجمعة (`product_daily_metrics`)
صف **واحد فقط** لكل `(product_id, metric_date)` — **sparse** (يُنشأ فقط عند وجود نشاط فعلي):

| العمود | النوع | دلالة |
|---|---|---|
| `product_id` | `BIGINT UNSIGNED` NOT NULL | FK→`products` (`cascadeOnDelete`) أو indexed |
| `metric_date` | `DATE` (UTC) NOT NULL | يوم UTC موحّد |
| `impressions_count` | `INT UNSIGNED` default 0 | ظهور مؤهل (50% لمدة 1ث) |
| `views_count` | `INT UNSIGNED` default 0 | فتح تفاصيل المنتج |
| `engaged_views_count` | `INT UNSIGNED` default 0 | مشاهدة مطولة (مرة لكل زيارة) |
| `favorites_added_count` | `INT UNSIGNED` default 0 | من `WishlistApiController` (موثوق) |
| `favorites_removed_count` | `INT UNSIGNED` default 0 | من `WishlistApiController` (موثوق) |
| `cart_added_count` | `INT UNSIGNED` default 0 | Client-side (إشارة منخفضة الثقة) |
| `cart_removed_count` | `INT UNSIGNED` default 0 | Client-side (إشارة منخفضة الثقة) |
| `purchased_qty` | `INT UNSIGNED` default 0 | من `OrderWorkflowService` / `order_fulfillment_items` (موثوق) |
| `reversed_qty` | `INT UNSIGNED` default 0 | إرجاع/إلغاء مؤكد (موثوق) |
| `dirty_for_ranking` | `BOOLEAN` default true | علامة للمنتجات المتأثرة (Phase 4) |
| `updated_at` | `TIMESTAMP` (UTC) | |

**الفهارس:**
- `PRIMARY KEY (product_id, metric_date)` (أو `UNIQUE(product_id, metric_date)`) — يقلل حجم الـ index مقارنة بـ `id` إضافي.
- `INDEX (metric_date)` (`idx_pdm_date`) — التنظيف بعد 90 يوماً وقراءة النوافذ الزمنية.
- `INDEX (dirty_for_ranking, product_id)` (`idx_pdm_dirty`) — أو جدول/فهرس `dirty_products` خفيف في Phase 4.

### ج) مفتاح منع تكرار الأحداث التجارية (`discovery_business_markers` — دائم بدون TTL قصير)
- الأحداث التجارية (`product_purchased`, `product_purchase_reversed`, `product_favorited`) لا يُكتفى فيها بـ TTL قصير (7 أيام):
  - **`UNIQUE(source_type, source_id, transition_key)`** — مثال:
    - شراء/تسليم: `('fulfillment_item', 4821, 'delivered:2')`
    - إرجاع: `('fulfillment_item', 4821, 'returned:1')`
  - **ملاحظة:** نستخدم `order_fulfillment_items` الموجود أصلاً كمصدر الحقيقة لإعادة البناء/التصحيح، وهذا الجدول الصغير يسجل فقط `marker` للمعاملة المطبقة (وليس نسخة مالية!).

### د) سياسة Feature Flags (كلها `false` افتراضياً)
```dotenv
PRODUCT_EVENTS_ENABLED=false
PRODUCT_EVENT_PROCESSING_ENABLED=false
PRODUCT_INTEREST_COLLECTION_ENABLED=false
```
- **ضمان أمان مهم:** لا يُفعّل `PRODUCT_EVENTS_ENABLED` في الإنتاج قبل نجاح **Phase 3** (حتى لا ينمو جدول الدفعات في انتظار مستهلك).

---

## 4. عقد الدفعات (Flutter → Laravel API)
- المسار المقترح: `POST /api/v1/products/events` (مغلق خلف `PRODUCT_EVENTS_ENABLED`).
- الحجم الأقصى للطلب: **32 KiB**، حتى **50 حدثاً/دفعة**، flush كل **30–60 ثانية** أو عند بلوغ الحد.
- **مسموح من Flutter فقط:** `product_impression`, `product_viewed`, `product_engaged_view`, `product_added_to_cart`, `product_removed_from_cart`.
- **مرفوض من Flutter (`422`):** `product_favorited`, `product_unfavorited`, `product_purchased`, `product_purchase_reversed`.
- **هوية المالك:** تُستخلص من الخادم فقط (`auth:sanctum` أو `X-Guest-Token` موقّع/محدد) — يُرفض أي `customer_id` قادم في الـ body.
- **الضوابط:**
  - Rate limit لكل `principal_scope` + حد عالمي.
  - التحقق من صلاحية `product_id` دفعة واحدة (`whereIn` استعلام واحد).
  - تسامح ساعة الجهاز (`occurred_at` داخل نافذة محددة مثل `[-24h, +5m]` UTC).
  - التخزين المؤقت في Flutter: حد أقصى **200 حدث أو 24 ساعة**، retry بـ exponential backoff + jitter بنفس `batch_id`.

---

## 5. ضمان عدم فقدان الدفعات أو مضاعفة المؤشرات عند إعادة تسليم Cloudflare

**طبقتان مستقلتان من الحماية (Defense in Depth):**
1. **قبل الـ HTTP ACK (Durable Write):**
   - Cloud Run يدرج الدفعة في `discovery_event_batches` بـ `status = 'pending'` قبل إرجاع `202 Accepted`.
   - إذا فشل الإدراج أو امتلأ الحد الأقصى للـ backlog → يُرجع `429`/`503` (لا يُفقد شيء بعد قبوله).
2. **أثناء التجميع (Transactional Atomic Apply في Hostinger Consumer — Phase 3):**
   ```text
   BEGIN TRANSACTION
     1. SELECT id, status, payload FROM discovery_event_batches
        WHERE id = ? FOR UPDATE
     2. إذا status == 'applied' → COMMIT وأرجع 204 ACK (إعادة تسليم آمنة، صفر مضاعفة!)
     3. جمّع العناصر داخل الدفعة في الذاكرة حسب (product_id, metric_date)
        ورتّب المفاتيح تصاعدياً (تقليل Deadlocks في MySQL!)
     4. INSERT INTO product_daily_metrics (...) VALUES (...)
        ON DUPLICATE KEY UPDATE
          impressions_count = impressions_count + VALUES(impressions_count), ...
     5. UPDATE discovery_event_batches
        SET status = 'applied', completed_at = UTC_TIMESTAMP()
        WHERE id = ?
   COMMIT
   → ACK (204 No Content) فقط بعد نجاح COMMIT!
   ```
   - **إعادة تسليم بعد Commit وقبل ACK:** الخطوة (2) تجد `status = 'applied'` → ترجع `204` بلا أي زيادة.
   - **تعطل/فشل قبل Commit:** الـ Transaction تُتراجع بالكامل (`ROLLBACK`) → تبقى `pending` وتُعاد معالجتها بأمان.
   - **وصول رسالتين متزامنتين لنفس `batch_id`:** `SELECT ... FOR UPDATE` يسلسلهما؛ الأولى تطبّق والثانية ترى `applied`.

---

## 6. تقديرات التخزين ومعدل الكتابة (سيناريو 5,000 منتج / 1,000 عميل نشط يومياً / 100 حدث لكل عميل / 25 حدثاً لكل دفعة)

| المكون | عدد الصفوف التقديري | حجم تقريبي (صف + فهرس) | مقارنة مع V1.0 |
|---|---:|---:|---|
| أرشيف الأحداث الخام (V1.0 — **ملغى**) | 3,000,000 / 30 يوم | **~600–900 MB+** | ❌ ملغى |
| `discovery_event_batches` (payload 24 ساعة) | ~4,000 صف | ~8–16 MB (قبل التفريغ) | ✅ مؤقت ومحدود |
| `discovery_event_batches` (compact receipts 7 أيام) | ~28,000 صف | ~6–10 MB (بلا payload) | ✅ ينظّف دورياً |
| `product_daily_metrics` (90 يوماً، حد أعلى sparse) | ≤ 450,000 صف (الواقعي غالباً أقل بكثير) | ~35–55 MB | ✅ صفوف يومية مجمعة فقط |
| `product_ranking_scores` (Phase 4) | ~5,000 صف | < 1 MB | ثابت |

**انخفاض معدل الكتابة على MySQL:**
- بدلاً من **100,000 INSERT/يوم** في أرشيف خام (مع تضخم فهارسه)، يصبح لدينا:
  - ~**4,000 INSERT/يوم** في `discovery_event_batches` (بكتابة دفعة واحدة).
  - ~**4,000 batch upserts/يوم** (تُجمع داخل `product_daily_metrics` بترتيب مفاتيح ثابت).
  - **انخفاض يقارب ~96%** في عدد عمليات الـ INSERT الفردية على MySQL!

### سياسة الاحتفاظ والتنظيف (Retention)
| البيانات | المدة | طريقة التنظيف |
|---|---|---|
| `payload` للدفعات `applied` | **24–72 ساعة** | `UPDATE ... SET payload = NULL` على دفعات (500 صف/مرة) |
| الدفعات `pending`/`processing`/`failed` | لا تُحذف تلقائياً | مراقبة + تنبيه عند تجاوز عمر الـ backlog |
| `compact receipt` للدفعة | **7 أيام** (أطول من نافذة retry/DLQ) | `DELETE ... LIMIT 500` عبر `idx_deb_expires_at` |
| `product_daily_metrics` | **90 يوماً** | `DELETE ... LIMIT 500` عبر `idx_pdm_date` |
| `discovery_business_markers` | **دائم** (حجم ضئيل جداً مرتبط بالطلبات الفعلية فقط) | بدون TTL قصير |

---

## 7. الخصوصية و `opt-out`
- عند تفعيل `personalization_opt_out = true` في `customers.user_setting`:
  - لا يُربط الحدث بملف اهتمام شخصي (`customer_interest_profiles` في Phase 7).
  - يمكن (وفق سياسة الخصوصية) احتسابه ضمن الإحصاءات العامة المجمّعة مجهولة الهوية (`product_daily_metrics`) فقط.
- لا يُطبع `payload` أو `guest_token` أو أي PII في السجلات (`logs`).
- حذف حساب العميل يشمل مسح بياناته المرتبطة (جلسات/ملفات اهتمام) ومنع إعادة بنائها من دفعات متأخرة.

---

## 8. خطة التنفيذ المحلية عند اعتمادك لهذا التصميم
1. Migrations محلية فقط (`discovery_event_batches`, `product_daily_metrics`, `discovery_business_markers`).
2. `config/discovery.php` بجميع الـ Feature Flags = `false`.
3. `POST /api/v1/products/events` مع validation + canonical `payload_hash` + rate limiting + حماية ضد أحداث الأعمال المزيفة.
4. ربط **مؤجل خلف Flag** مع `WishlistApiController` و`OrderWorkflowService` عبر خدمة نظيفة `DiscoveryBusinessEventRecorder`.
5. خدمة تجميع محلية قابلة للاختبار (`DiscoveryBatchAggregatorService`) تثبت الضمانات في القسم 5 (دون بدء Cloudflare Phase 3).
6. في Flutter (Riverpod 3): خدمة batching محلية محدودة (200 حدث / 24 ساعة) غير مفعلة افتراضياً.
7. اختبارات وحدات وتكامل + تقرير `PHASE_02_INTERACTION_TRACKING_REPORT.md` + تحديث `IMPLEMENTATION_STATUS.md`.

---

**بانتظار مراجعتك واعتمادك لهذا التصميم قبل كتابة أي كود أو Migrations لـ Phase 2.**
