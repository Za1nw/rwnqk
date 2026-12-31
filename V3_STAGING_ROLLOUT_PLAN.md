# RWNAQK Product Discovery V3.0 — Staging & Incremental Rollout Plan

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** خطة جاهزة للاعتماد — **لم يُنفَّذ أي نشر أو Migration على الإنتاج**  
**المرجع:** [V3_FINAL_VERIFICATION_REPORT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/V3_FINAL_VERIFICATION_REPORT.md)

---

## 1. المتطلبات الإلزامية قبل تفعيل Staging (Pre-Staging Gate)

1. **حفظ Commits في Git محلياً (PowerShell):**
   - تنفيذ أوامر `git add` / `git commit` المنفصلة الموثقة في تقارير المراحل **11B → 11C → 11D → 11E** ثم ملفات تقرير **11F** (مراجعة `git diff --cached` والتأكد من عدم تضمين أي `.env` أو مفاتيح سرية).
2. **مطابقة إصدار MySQL/MariaDB:**
   - التحقق (للقراءة فقط) من إصدار MySQL/MariaDB الفعلي على **Hostinger** مقارنة بإصدار الاختبار المحلي (`26.7.0`)، خصوصاً دعم قيود `CHECK` في `2026_12_30_000002_create_customer_context_interest_tables.php`.
3. **إعداد بيانات الكتالوج (يدوياً عبر لوحة الإدارة):**
   - ربط تصنيف مناسب للمنتج `ID: 85`.
   - تحديد `target_audience` للتصنيفات الفرعية المختصة (`عطور رجالية`, `عطور نسائية`, `أحذية نسائية`, `أحذية رجالية`, `الحقائب النسائية`, إلخ) قبل تفعيل `PRODUCT_CONTEXT_RANKING_ENABLED`.
4. **مراجعة اختيار أوزان التنويع (مجهّز للتجربة خلف متغير بيئة مستقل):**
   - أُضيف `DISCOVERY_DIVERSITY_PROFILE` في `config/discovery.php`؛ الافتراضي `baseline` (`50/20/20/10, max_cat=3, λ=0.80`) ويمكن تفعيل **`alt_b`** (`70/10/10/10, max_cat=5, λ=0.88`) في **التجربة المحلية وStaging فقط** مع إمكانية التراجع الفوري إلى `baseline`.
5. **المراجعة البصرية الحية + اختبار الجهاز عبر `dev.rwnqk.com`:**
   - فتح صفحات الإدارة الثلاث في متصفح محلي (`AR/EN` + `Light/Dark`) بعد تسجيل الدخول، وتنفيذ اختبار Flutter E2E على `emulator-5554` عبر Cloudflare Test Queue/Worker مع قياس الحداثة الحية (`< 120s`).
6. **حالة الأداء (`5k`):**
   - القياس المنفرد (**SOLO**) على MySQL `26.7.0` حقّق **`5k create p95 = 537.80 ms`** (`PASS < 800ms`)؛ وعند تجاوز `5k` منتج تحت التزامن لاحقاً (`4-worker p95 = 957.93 ms`) يمكن تطبيق التحسين المحدود الموثق في [V3_FINAL_VERIFICATION_REPORT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/V3_FINAL_VERIFICATION_REPORT.md#L72-L75) (استبدال استعلامات `array_chunk WHERE IN` بـ `JOIN products`).

---

## 2. ترتيب التنفيذ التدريجي في Staging (دون المساس بالإنتاج)

### الخطوة 1: Migration الإضافية (مرة واحدة من بيئة مخوّلة)
```powershell
php artisan migrate --path=Modules/Shop/database/migrations/2026_12_30_000002_create_customer_context_interest_tables.php --force
```
*(إضافية فقط — لا تعدّل أو تحذف أي جدول V2 أو جدول تجاري).*

### الخطوة 2: جمع Shadow فقط (لا تغيير على ترتيب المستخدمين!)
```dotenv
PRODUCT_CONTEXT_COLLECTION_ENABLED=true
PRODUCT_RECENT_INTENT_ENABLED=true
PRODUCT_CONTEXT_RANKING_ENABLED=false
PRODUCT_CONTEXT_ADMIN_ENABLED=true
DISCOVERY_FORCE_GLOBAL_FALLBACK=false
DISCOVERY_DIVERSITY_PROFILE=alt_b
```
- **المدة:** 24–48 ساعة على حسابات اختبار داخلية.
- **معيار النجاح:** نمو `customer_context_interests` و`customer_recent_intents` دون تكرار أو أخطاء `CHECK`، وقياس **الحداثة الحية الفعلية** (`p95 < 120s`) عبر Cloudflare Test Queue + Worker + Hostinger Cron.

### الخطوة 3: تفعيل الترتيب السياقي V3 لحسابات Canary فقط
```dotenv
PRODUCT_CONTEXT_RANKING_ENABLED=true
DISCOVERY_CANARY_CUSTOMER_IDS=<id1>,<id2>
DISCOVERY_ROLLOUT_PERCENT=0
```
- **التحقق:**
  - التبديل بين جلسة الساعات الرجالية وجلسة حقائب الهدايا النسائية + السحب للتحديث (`refresh=1`).
  - التأكد من `0` `Brand Spillover`، وحترم `opt-out -> opt-in` عبر `privacy_epoch`.
  - مراقبة `discovery:health`، `failed_batches = 0`، وزمن إنشاء الجلسة في Cloud Run (`p95 < 800ms` على الكتالوج الفعلي).

### الخطوة 4: التوسع التدريجي (ممنوع قبل اعتماد Phase 9C الصريح)
- `10%` → مراقبة 48 ساعة → `25%` → `50%` → `100%` (عند نجاح جميع بوابات CTR / الأداء / الأخطاء / `opt-out`).

---

## 3. مسؤولية Feature Flags حسب البيئة

| المفتاح | Cloud Run (API/Ingest) | Hostinger (Consumer/Cron) | ملاحظة |
|---|---:|---:|---|
| `PRODUCT_CONTEXT_COLLECTION_ENABLED` | `true` (لحفظ لقطة السياق) | `true` (للكتابة في V3) | يجب تطابق القيمتين |
| `PRODUCT_RECENT_INTENT_ENABLED` | `true` | `true` | مطلوب للكتابة والقراءة |
| `PRODUCT_CONTEXT_RANKING_ENABLED` | `true` (بعد Shadow) | اختياري (للمعاينة) | يفرض الوسم `-ctx3` |
| `PRODUCT_CONTEXT_ADMIN_ENABLED` | — | `true` | واجهة الإدارة |
| `DISCOVERY_FORCE_GLOBAL_FALLBACK` | `false` (إلا عند الطوارئ) | `false` | يحول فوراً إلى `v1.0-global` |
| `DISCOVERY_DIVERSITY_PROFILE` | `alt_b` (Staging) / `baseline` (افتراضي) | — | يضبط أوزان التنويع والاستكشاف فقط دون تغيير معادلات الترتيب |
| `DISCOVERY_SESSION_MIN_REFRESH_SECONDS` | `60` | `60` | Rate Limit ذري |
| `DISCOVERY_SCHEDULED_PRUNE_ENABLED` | — | `true` | يبقى مفعّلاً حتى عند Rollback |

---

## 4. خطة التراجع الآمن للطوارئ (`Zero-Data-Loss Rollback`)

1. **التراجع السريع عن أوزان التنويع `Alt B` (إن لوحظ انخفاض في تنوع التصنيفات في Staging):**
   ```dotenv
   DISCOVERY_DIVERSITY_PROFILE=baseline
   ```
   *(يعيد `50/20/20/10`, `max_category_per_window=3`, `mmr_lambda=0.80` فوراً بدون أي Migration).*
2. **إيقاف الترتيب السياقي مع منع عودة `Brand Spillover` فوراً:**
   ```dotenv
   PRODUCT_CONTEXT_RANKING_ENABLED=false
   DISCOVERY_FORCE_GLOBAL_FALLBACK=true
   ```
   *(ينشئ جلسات **`v1.0-global`** معزولة تماماً، بدون أي مساس بالجداول أو البيانات).*
3. **إيقاف المحرك بالكامل عند تعطل شديد:**
   - `PRODUCT_DISCOVERY_ENABLED=false` (يعيد `503 disabled` → يتراجع Flutter تلقائياً للـ API التقليدي).
4. **إيقاف الجمع عند ضغط DB:**
   - `PRODUCT_CONTEXT_COLLECTION_ENABLED=false` و`PRODUCT_RECENT_INTENT_ENABLED=false` (ويستمر `discovery:prune-expired` بتنظيف الصفوف المنتهية بأمان).
5. **ممنوع:** لا تشغّل `migrate:rollback` في بيئة إنتاجية، ولا تحذف بيانات العملاء يدوياً.
