# PRODUCTION ROLLOUT PLAN — RWNAQK Product Discovery Engine v2.0 (Phase 9C)

**التاريخ:** 2026-12-29  
**الحالة:** خطة جاهزة للاعتماد — **لم يُنفذ أي Migration أو نشر أو تفعيل Feature Flag على الإنتاج.**  
**المعيار المرجعي:** جميع المراحل المحلية **0 إلى 9B** و**Final Integration Verification** و**Final Performance Optimization** مكتملة ومعتمدة محلياً.

---

## أولاً: قائمة التحقق من البنية التشغيلية (قبل Staging / Production)

> **تنبيه أمني:** لا يمكن فحص Hostinger أو Cloudflare أو Cloud Run من هذه الجلسة المحلية. البنود المعلّمة بـ `PENDING` يجب تنفيذها **بصلاحيات قراءة فقط** قبل اعتماد الانتقال إلى Staging أو Canary.

| البند | المطلوب التحقق منه | القيمة المحلية / المرجعية بالكود | الحالة |
|---|---|---|---|
| **Hostinger MySQL / MariaDB** | تنفيذ `SELECT VERSION(), @@version_comment;` ومطابقة سلوك `BINARY(32)` و`INSERT ... ON DUPLICATE KEY UPDATE` و`SELECT ... FOR UPDATE` | Docker محلي: `MySQL 26.7.0 (GPL)` | **PENDING (يتطلب Hostinger)** |
| **حجم الكتالوج الحقيقي** | `SELECT COUNT(*) FROM products WHERE status = 1 AND deleted_at IS NULL;` | قياساتنا المحلية: `1k` (`p95=508ms`), `5k` (`1,002ms`), `10k` (`1,718ms`) | **PENDING (يتطلب Hostinger)** |
| **Scheduler & cron (Hostinger)** | التأكد من عمل `* * * * * php artisan schedule:run` وعدم تشغيل `queue:work` القديم | `routes/console.php` يحتوي 5 مهام مجدولة بـ `withoutOverlapping()` ومقفولة بـ Flags | **PENDING (يتطلب Hostinger)** |
| **Cloudflare Queue & Worker** | التأكد من `max_retries`, `retry_delay`, **DLQ retention** (يجب أن تكون `< 14 يوم` لتغطية `receipt_retention_days`), `worker timeout >= 60s` | `config/queue.php`: `lease_seconds=120`, `default_retry_delay=30`, `max_publish_retries=3`, `outbox_fallback=true`, `after_commit=true`, `rate_limit=120/min`, `AggregateDiscoveryBatchesJob` ضمن `allowed_jobs` | **PENDING (يتطلب Cloudflare)** |
| **Cloud Run** | مهلة الطلب (`request timeout >= 30s`), التزامن (`concurrency`), الذاكرة (`>= 512MiB` لـ PHP + `1k-5k` products: ذروة `64–100MB` للطلب الواحد) | قياس محلي: `64MB` (1k)، `100MB` (5k)، `130MB` (10k) | **PENDING (يتطلب GCP)** |
| **توزيع Feature Flags** | مزامنة متغيرات `PRODUCT_*` بين `.env` في **Hostinger** و**Cloud Run** | جميعها `false` افتراضياً في `config/discovery.php` | **PENDING (يتطلب بيئة النشر)** |
| **تفعيل Flutter للمجموعة التجريبية** | ربط `discoveryEnabledProvider` و`discoveryTelemetryEnabledProvider` بمفاتيح **Firebase Remote Config** (`product_discovery_enabled=false`, `product_discovery_telemetry_enabled=false`) | **مكتمل بالكود المحلي:** مربوطان فعلياً بـ `remoteConfigProvider` مع افتراضي آمن `false` وسلطة نهائية للخادم (`503 disabled` يمنع حلقات إعادة المحاولة) | **DONE LOCALLY (لا تُنشر القيم بعد)** |

---

## ثانياً: خطة اختبارات Staging المعزولة

**المتطلبات اللازمة لتنفيذ Staging:**
1. قاعدة بيانات MySQL/MariaDB معزولة مطابقة لإصدار Hostinger (مع نسخة اصطناعية/مُجهّلة مطابقة لحجم كتالوج رونقك).
2. Cloudflare Queue + Worker معزول لبيئة Staging (دون إرسال أي رسائل اصطناعية إلى طابور الإنتاج).
3. صلاحية الوصول إلى نسخة Staging من Cloud Run وHostinger Cron.

**اختبارات Staging الإلزامية قبل Canary:**
1. تنفيذ الهجرات الخمس الجديدة (`000001` إلى `000005` — مع `event_key BINARY(32)` في `000002`).
2. التحقق من المسار الكامل End-to-End:  
   `Flutter → Cloud Run API → discovery_event_batches → Cloudflare Queue/Worker → Hostinger Consumer → product_daily_metrics → customer_interest_profiles → product_ranking_scores → GET /api/v1/products/discover → Flutter`.
3. قياس `HTTP p50/p95/p99` مقابل `GET /api/v1/products` بحجم الكتالوج الفعلي واستهلاك الذاكرة تحت طلبات متزامنة.
4. التحقق من عدم تكرار المؤشرات عند إعادة تسليم نفس الرسالة (`redelivery`).
5. التحقق من اختلاف الترتيب حسب الجنس وملف الاهتمامات، واحترام `personalization_opt_out`.
6. التحقق من إيقاف المحرك والرجوع الفوري إلى `GET /api/v1/products` دون أخطاء.

> إذا لم تتوفر بيئة Staging حالياً، **لا يُسمح** باستبدالها باختبارات ضغط على الإنتاج.

---

## ثالثاً: متغيرات البيئة المطلوبة (دون أسرار)

يجب ضبط هذه المتغيرات في **كل من Cloud Run وHostinger** وإبقاء جميع Flags = `false` عند أول نشر:

```env
# Feature Flags (الوضع الأولي الآمن بعد النشر)
PRODUCT_DISCOVERY_ENABLED=false
PRODUCT_AUDIENCE_ENABLED=false
PRODUCT_EVENTS_ENABLED=false
PRODUCT_EVENT_PROCESSING_ENABLED=false
PRODUCT_INTEREST_COLLECTION_ENABLED=false
PRODUCT_PERSONALIZATION_ENABLED=false
PRODUCT_EXPLORATION_ENABLED=false

# Targeted Canary Rollout Gate (يتحكم في من يرى /api/v1/products/discover)
DISCOVERY_CANARY_CUSTOMER_IDS=
DISCOVERY_ROLLOUT_PERCENT=0

# Resource Protection & Retention Defaults
DISCOVERY_MAX_BATCH_BYTES=32768
DISCOVERY_MAX_EVENTS_PER_BATCH=50
DISCOVERY_MAX_PENDING_BATCHES=10000
DISCOVERY_MAX_PENDING_BYTES=104857600
DISCOVERY_RECEIPT_RETENTION_DAYS=14
DISCOVERY_EVENT_DEDUP_TTL_HOURS=48
DISCOVERY_PRUNE_CHUNK_SIZE=500
DISCOVERY_SESSION_TTL_MINUTES=60
DISCOVERY_SNAPSHOT_FORMAT=pack_gz
```

---

## رابعاً: ترتيب النشر الآمن (Zero-Downtime Deployment Sequence)

يجب الالتزام بالترتيب التالي حرفياً للحفاظ على توافق نسخ Flutter القديمة:

1. **مراجعة Migrations المعلقة من بيئة واحدة مخولة فقط (قبل `migrate --force`):**
   ```bash
   # قراءة فقط — تحقق من عدم وجود هجرات غير مقصودة أو مكررة
   php artisan migrate:status --pending
   # يُنفذ من بيئة نشر واحدة مخولة فقط بعد أخذ نسخة احتياطية كاملة وموافقة صريحة
   php artisan migrate --force
   ```
   *(لا تُنفذ Migrations من أكثر من بيئة بالتوازي. جميع الجداول جديدة أو أعمدة nullable/default آمنة؛ لا تؤثر على الطلبات أو النسخ القديمة.)*
2. **مطابقة مسؤولية كل Feature Flag بين Cloud Run وHostinger:**
   - **Cloud Run (API):** `PRODUCT_DISCOVERY_ENABLED`, `PRODUCT_AUDIENCE_ENABLED`, `PRODUCT_EVENTS_ENABLED`, `PRODUCT_PERSONALIZATION_ENABLED`, `PRODUCT_EXPLORATION_ENABLED`, `DISCOVERY_CANARY_CUSTOMER_IDS`, `DISCOVERY_ROLLOUT_PERCENT`.
   - **Hostinger (Consumer & Scheduler):** `PRODUCT_EVENT_PROCESSING_ENABLED`, `PRODUCT_INTEREST_COLLECTION_ENABLED`, `PRODUCT_DISCOVERY_ENABLED` (لإعادة حساب الدرجات المجدولة).
3. **قياس Cloud Run Concurrency والذاكرة قبل اعتماد حدود التشغيل:**
   - التحقق من استهلاك الذاكرة الفعلي تحت التزامن المستهدف (القياس المحلي للطلب الواحد: `64MB` عند `1k`، `100MB` عند `5k`، `130MB` عند `10k`) وضبط `memory`/`concurrency` على Cloud Run وفق ذلك.
4. **التحقق من Idempotency عبر كامل نافذة إعادة التسليم والاسترداد:**
   - التأكد من أن `DISCOVERY_RECEIPT_RETENTION_DAYS=14` و`DISCOVERY_EVENT_DEDUP_TTL_HOURS=48` يغطيان فعلياً أقصى `retry + DLQ + client replay` في Cloudflare.
5. **فصل اختبار Staging بالكامل:**
   - قاعدة بيانات وطابور Cloudflare Worker معزولان كلياً عن النظام التجاري وطابور الإنتاج.
6. **نشر كود Laravel على Hostinger Consumer + مسح الكاش:**
   ```bash
   php artisan config:clear && php artisan config:cache
   ```
7. **نشر كود Laravel API على Cloud Run** (جميع Flags ما زالت `false`).
8. **تشغيل حساب الدرجات الأولي يدوياً وعلى دفعات (خارج الذروة):**
   ```bash
   php artisan discovery:recalculate-rankings --full --chunk=200
   ```
9. **تحديث Scheduler على Hostinger:** (مهام الاكتشاف موجودة مسبقاً في `routes/console.php` وخاملة ما دامت Flags = `false`).
10. **نشر تحديث Flutter** (مفاتيح `product_discovery_enabled=false` و`product_discovery_telemetry_enabled=false` في Remote Config؛ لا تُفعّل القيم على Firebase الإنتاجي قبل Canary).

---

## خامساً: خطة الإطلاق التدريجي (Canary Rollout)

**ترتيب تشغيل Flags داخل الخادم (إلزامي):**
1. **المرحلة 0 — المعالجة الخلفية فقط (صفر أثر على العملاء):**
   - تفعيل `PRODUCT_EVENT_PROCESSING_ENABLED=true` على Hostinger فقط، ثم مراقبة `php artisan discovery:health`.
2. **المرحلة 1 — جمع التفاعلات (مع استمرار الترتيب التقليدي):**
   - تفعيل `PRODUCT_EVENTS_ENABLED=true` و`PRODUCT_INTEREST_COLLECTION_ENABLED=true`.
   - التأكد من تدفق الدفعات ومعالجتها وعودة `pending_batches` إلى `0` بعد كل دورة Cron.
3. **المرحلة 2 — Canary (حسابات اختبار محددة فقط):**
   - تفعيل `PRODUCT_DISCOVERY_ENABLED=true`, `PRODUCT_AUDIENCE_ENABLED=true`, `PRODUCT_PERSONALIZATION_ENABLED=true`, `PRODUCT_EXPLORATION_ENABLED=true`.
   - ضبط `DISCOVERY_CANARY_CUSTOMER_IDS=id1,id2,id3` و`DISCOVERY_ROLLOUT_PERCENT=0`.
   - مراقبة لمدة **48 ساعة** على الأقل.

**بوابات الانتقال (لا يُنفذ أي انتقال تلقائياً دون مراجعة واعتماد):**

| المرحلة | النسبة | مدة المراقبة الدنيا | شروط العبور |
|---|---|---|---|
| **Canary** | حسابات محددة (`0%`) | 48 ساعة | `5xx = 0%`, لا تكرار بالمنتجات، معالجة الدفعات طبيعية، لا تراجع بطلبات المتجر |
| **Wave 1** | `DISCOVERY_ROLLOUT_PERCENT=10` | 48–72 ساعة | `discover` create `p95 < 800ms`, cursor `p95 < 300ms`, `failed_batches = 0`, معدل أخطاء `< 0.5%` |
| **Wave 2** | `DISCOVERY_ROLLOUT_PERCENT=25` | 72 ساعة | استقرار حجم MySQL + `backlog_age < 15min` + عدم ارتفاع تكلفة Cloudflare Queues عن المقدر |
| **Wave 3** | `DISCOVERY_ROLLOUT_PERCENT=50` | 72 ساعة | استقرار مؤشرات التحويل ورضا المستخدمين وCPU/RAM في Hostinger وCloud Run |
| **Full** | `DISCOVERY_ROLLOUT_PERCENT=100` | مستمر | اعتماد نهائي من المالك |

---

## سادساً: الأداء الفعلي والتكاليف المقدرة

- **الأداء الفعلي المقاس محلياً (`MySQL 26.7.0`، `limit=20`):**
  - **1,000 منتج:** إنشاء جلسة `p95 = 508.40ms` (العميلة المخصّصة `344.55ms`) | صفحات Cursor `p95 = 70.12ms` (`5q`) | `RAM = 64MB`.
  - **5,000 منتج:** إنشاء جلسة `p95 = 1,002.11ms` | صفحات Cursor `p95 = 82.36ms` (`5q`) | `RAM = 100MB`.
  - **10,000 منتج:** إنشاء جلسة `p95 = 1,717.94ms` | صفحات Cursor `p95 = 85.28ms` (`5q`) | `RAM = 130MB`.
- **حجم `discovery_event_dedup_keys` بعد اعتماد `BINARY(32)`:**
  - `100,000` مفتاح = **`17.09 MB`** (توفير **`37.1%`** مقارنة بـ `CHAR(64)`).
- **تقدير Cloudflare Queues (دفعات مجمّعة: ~25 حدث/دفعة، ~20 دفعة/Job):**
  - عند **100,000 تفاعل/يوم** ← ~`4,000` دفعة/يوم ← ~`200` رسالة Queue/يوم (~`6,000` رسالة/شهر — ضمن الباقة المجانية/الأساسية بسهولة).
  - عند **1,000,000 تفاعل/يوم** ← ~`40,000` دفعة/يوم ← ~`2,000` رسالة Queue/يوم (~`60,000` رسالة/شهر).

---

## سابعاً: إجراءات المراقبة والتراجع الآمن (Rollback)

**أوامر المراقبة الدورية (قراءة فقط):**
- لوحة الإدارة: صفحة `Product Discovery` (`DiscoveryAdminStatusController`).
- سطر الأوامر: `php artisan discovery:health`

**خطوات التراجع (دون حذف أي جداول أو بيانات — ممنوع استخدام `migrate:rollback` كأداة تراجع تشغيلية):**
1. **إيقاف العرض الجديد فوراً:**
   ```env
   PRODUCT_DISCOVERY_ENABLED=false
   DISCOVERY_ROLLOUT_PERCENT=0
   ```
   *(يعود Flutter والـ API تلقائياً إلى `GET /api/v1/products` دون أي أخطاء.)*
2. **إيقاف قبول تفاعلات جديدة:**
   ```env
   PRODUCT_EVENTS_ENABLED=false
   ```
   *(يُرجع `POST /api/v1/products/events` HTTP `503 disabled` فيتوقف Flutter عن الإرسال فوراً.)*
3. **اترك `PRODUCT_EVENT_PROCESSING_ENABLED=true` مؤقتاً** إذا كانت المعالجة نفسها سليمة حتى تُفرّغ الدفعات المقبولة سابقاً، ثم أوقفه بعد وصول `pending_batches` إلى `0`.
4. **إذا كان الخلل في المعالجة الخلفية نفسها:** اضبط `PRODUCT_EVENT_PROCESSING_ENABLED=false` فوراً مع الاحتفاظ بالدفعات المعلقة في MySQL للاسترداد بعد الإصلاح.

---

## ثامناً: ملخص الاعتمادات المتبقية قبل تنفيذ Phase 9C

1. التحقق من **Hostinger** (إصدار MySQL/MariaDB + عدد المنتجات النشطة + حالة `cron schedule:run`).
2. التحقق من **Cloudflare** (DLQ retention + Retry settings + Worker timeout) و**Cloud Run** (timeout/concurrency/memory).
3. ~~ربط `discoveryEnabledProvider` و`discoveryTelemetryEnabledProvider` في **Flutter** بـ Firebase Remote Config~~ — **مكتمل محلياً** (`product_discovery_enabled=false` و`product_discovery_telemetry_enabled=false` دون نشر قيم على Firebase الإنتاجي).
4. تنفيذ اختبار **Staging** معزول بالمسار الكامل قبل أول تفعيل Canary.
