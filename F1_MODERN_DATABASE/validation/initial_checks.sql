PRAGMA foreign_keys=ON;
PRAGMA foreign_key_check;
SELECT 'bad_lap_number' issue,lap_time_id id FROM lap_times WHERE lap_number<1;
SELECT 'bad_throttle' issue,telemetry_id id FROM car_telemetry WHERE throttle_pct NOT BETWEEN 0 AND 100;
SELECT 'unverified_overtake' issue,event_id id FROM overtaking_events WHERE event_type='VERIFIED_ON_TRACK' AND verification_status NOT IN('VERIFIED','PARTIALLY_VERIFIED');
SELECT session_id,driver_id,lap_number,COUNT(*) n FROM lap_times GROUP BY 1,2,3 HAVING n>1;