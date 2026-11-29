-- DEMO DATA ONLY. Fictional facility names with approximate Mumbai coordinates.
-- Before judging: replace with facilities the team has verified (call them, confirm
-- services/hours), set is_demo = false and last_verified_at to the call date.
insert into public.facilities
  (name, facility_type, address, latitude, longitude, phone, services, opening_hours, last_verified_at, source_note, is_demo)
values
  ('DEMO Sanjeevani Diagnostics', 'diagnostic_lab', 'Near station (W), Borivali, Mumbai', 19.2295, 72.8560, null,
   '{CBC,THYROID_PROFILE,HBA1C,LIPID_PROFILE,LFT,KFT}', '7:00–21:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Kandivali Path Lab', 'diagnostic_lab', 'Mathuradas Road, Kandivali (W), Mumbai', 19.2050, 72.8410, null,
   '{CBC,THYROID_PROFILE,URINE_ROUTINE,VITAMIN_D,VITAMIN_B12}', '8:00–20:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Malad Imaging Centre', 'diagnostic_lab', 'S.V. Road, Malad (W), Mumbai', 19.1860, 72.8480, null,
   '{ULTRASOUND,XRAY,ECG,CT_SCAN}', '9:00–19:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Shatabdi Municipal Hospital', 'hospital', 'Kandivali (W), Mumbai', 19.2080, 72.8370, null,
   '{OPD,EMERGENCY,CBC,XRAY,ULTRASOUND,CARDIOLOGY}', '24 hours (demo)', null, 'Fictional demo record', true),
  ('DEMO Aarogya Heart Clinic', 'clinic', 'Thakur Village, Kandivali (E), Mumbai', 19.2100, 72.8750, null,
   '{CARDIOLOGY,ECG,ECHO}', '10:00–14:00, 17:00–21:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Jan Aushadhi Medical', 'pharmacy', 'Borivali (E), Mumbai', 19.2310, 72.8650, null,
   '{GENERIC_MEDICINES}', '9:00–22:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Dahisar Family Clinic', 'clinic', 'Dahisar (E), Mumbai', 19.2500, 72.8680, null,
   '{OPD,GENERAL_PHYSICIAN}', '9:00–13:00, 18:00–21:00 (demo)', null, 'Fictional demo record', true),
  ('DEMO Goregaon Diagnostics Hub', 'diagnostic_lab', 'Goregaon (W), Mumbai', 19.1650, 72.8490, null,
   '{CBC,THYROID_PROFILE,HBA1C,ULTRASOUND,MRI}', '7:00–22:00 (demo)', null, 'Fictional demo record', true);
