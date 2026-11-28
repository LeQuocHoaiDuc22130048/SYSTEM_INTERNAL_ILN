-- V85: Add negative/excluded keywords and typo-tolerant keywords to repair_service_catalog

ALTER TABLE repair_service_catalog
    ADD COLUMN IF NOT EXISTS excluded_keywords VARCHAR(500);

UPDATE repair_service_catalog
SET keywords = 'chết công suất,hỏng công suất,nổ công suất,lỗi công suất,chết cs,nổ igbt,chết igbt,hỏng igbt,module công suất',
    excluded_keywords = 'công suất sống,công suất vào và ra sống,công suất vào ra sống,igbt sống,cs sống'
WHERE code = 'ERR-IGBT-POWER' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'mạch kích,driver,lỗi kích,chết kích,opto kích',
    excluded_keywords = 'kích mềm đều,kích tốt,driver sống'
WHERE code = 'ERR-DRIVER-IGBT' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'hỏng relay,hổng relay,cháy relay,lỗi relay,hư relay,chết relay,rơ le,hỏng rơ le',
    excluded_keywords = 'relay sống,relay tốt'
WHERE code = 'ERR-RELAY-ACDC' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'biến áp nguồn,nguồn xung,bo nguồn,mất nguồn,cháy nguồn,hỏng nguồn,nổ nguồn',
    excluded_keywords = 'nguồn sống,nguồn tốt'
WHERE code = 'ERR-PSU-XFMR' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'phồng tụ,phù tụ,phù tự,cháy tụ,nổ tụ,hỏng tụ,xì tụ,khô tụ,tụ lọc',
    excluded_keywords = 'tụ tốt'
WHERE code = 'ERR-CAP-DC' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'bo xử lí,bo xử lý,lỗi dsp,hỏng dsp,board ac,board dc,nổ linh kiện,thủng bo,quá dòng,nhiệt độ,lỗi giao tiếp',
    excluded_keywords = 'bo xử lý sống,dsp sống'
WHERE code = 'ERR-DSP-BOARD' AND excluded_keywords IS NULL;

UPDATE repair_service_catalog
SET keywords = 'chết chống sét,hỏng chống sét,nổ chống sét,spd,cháy mc4,đứt dây mc4,cháy dây mc4',
    excluded_keywords = 'chống sét sống,chống sét tốt'
WHERE code = 'ERR-SURGE-MC4' AND excluded_keywords IS NULL;
