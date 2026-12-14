-- تصحيح مرة واحدة (بلاغ ORDER-PRINTER-ZONE-REASSIGN-SOURCETOOL-ISSUE §5، 14-12-2026) —
-- صفوف metafields_change القديمة بتاعة order_printer من غير sourceTool/newValue.
-- قاعدة البيانات: ecommoda-dev-logs
--
-- الترتيب:
--   ١) انشر Worker v2.12.0 الأول (وإلا صفوف جديدة بالشكل القديم هتتكتب بعد التصحيح).
--   ٢) سجّل Time Travel bookmark:  npx wrangler d1 time-travel info ecommoda-dev-logs
--   ٣) شغّل (أ) وتأكد إن العدد ≈ 13,662 + اللي اتضاف من 14-12 لحد النشر، و missing_value_after = 0.
--   ٤) شغّل (ب)، وبعدها (ج) لازم يرجّع 0.
--   الـ UPDATE idempotent: شرط sourceTool IS NULL بيمنع تشغيله مرتين على نفس الصف.
--   ⚠️ كل statement يتبعت سطر واحد لو هيتنفّذ من D1 Console (ecommoda-constants §8).

-- (أ) عدّ المرشّحين
SELECT COUNT(*) AS candidates, SUM(value_after IS NULL) AS missing_value_after,
       SUM(json_extract(extra,'$.metafieldKey') IS NULL) AS missing_key
FROM logs
WHERE tool = 'metafields_change' AND type = 'update'
  AND json_extract(extra,'$.source') = 'order_printer'
  AND json_extract(extra,'$.sourceTool') IS NULL;

-- (ب) التصحيح — workerTimestamp للقديم = عمود timestamp بتاع نفس الصف
UPDATE logs
SET extra = json_set(extra,
      '$.sourceTool',      'order_printer',
      '$.newValue',        value_after,
      '$.workerTimestamp', timestamp)
WHERE tool = 'metafields_change' AND type = 'update'
  AND json_extract(extra,'$.source') = 'order_printer'
  AND json_extract(extra,'$.sourceTool') IS NULL
  AND value_after IS NOT NULL;

-- (ج) تحقق — لازم 0 صف بعد التصحيح
SELECT COUNT(*) AS still_unfixed
FROM logs
WHERE tool = 'metafields_change' AND type = 'update'
  AND json_extract(extra,'$.source') = 'order_printer'
  AND (json_extract(extra,'$.sourceTool') IS NULL OR json_extract(extra,'$.newValue') IS NULL);
