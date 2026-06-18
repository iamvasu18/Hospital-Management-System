public with sharing class DoctorSlotPickerController {

    @AuraEnabled(cacheable=true)
    public static List<Map<String, Object>> getWeeklySlots(Id doctorId, String weekStartDate) {
        try {
            // Parse weekStartDate 'YYYY-MM-DD'
            List<String> parts = weekStartDate.split('-');
            Integer yr  = Integer.valueOf(parts[0]);
            Integer mo  = Integer.valueOf(parts[1]);
            Integer dy  = Integer.valueOf(parts[2]);
            Date weekStart = Date.newInstance(yr, mo, dy);
            Date weekEnd   = weekStart.addDays(4); // Mon–Fri inclusive

            // Query booked appointments for the doctor this week
            List<Appointment__c> booked = [
                SELECT Id, Appointment_Date__c, Start_Time__c
                FROM Appointment__c
                WHERE Doctor__c         = :doctorId
                  AND Appointment_Date__c >= :weekStart
                  AND Appointment_Date__c <= :weekEnd
                  AND Status__c NOT IN ('Cancelled', 'No_Show')
            ];

            // Build a Set of 'YYYY-MM-DD|HH:MM' keys for O(1) lookup
            Set<String> bookedKeys    = new Set<String>();
            Map<String, Id> keyToApptId = new Map<String, Id>();
            for (Appointment__c appt : booked) {
                if (appt.Appointment_Date__c != null && appt.Start_Time__c != null) {
                    String dateStr = formatDate(appt.Appointment_Date__c);
                    // Start_Time__c is a Time field; extract hours and minutes
                    Integer totalMins = Integer.valueOf(appt.Start_Time__c.hour() * 60 + appt.Start_Time__c.minute());
                    Integer slotHour  = totalMins / 60;
                    Integer slotMin   = Math.mod(totalMins, 60);
                    // Snap to nearest 30-min slot
                    Integer snapped   = (slotMin < 15) ? 0 : (slotMin < 45 ? 30 : 0);
                    if (slotMin >= 45) slotHour += 1;
                    String timeStr = formatTime(slotHour, snapped);
                    String key     = dateStr + '|' + timeStr;
                    bookedKeys.add(key);
                    keyToApptId.put(key, appt.Id);
                }
            }

            // Generate 5 days × 17 slots (09:00–16:30, 30-min increments)
            List<Map<String, Object>> slots = new List<Map<String, Object>>();
            for (Integer dayOffset = 0; dayOffset <= 4; dayOffset++) {
                Date slotDate   = weekStart.addDays(dayOffset);
                String dateStr  = formatDate(slotDate);
                Integer startHr = 9;   // 09:00
                Integer endHr   = 16;  // last slot starts 16:30
                Integer endMin  = 30;
                Integer slotHour = startHr;
                Integer slotMin  = 0;
                // 17 slots: 09:00,09:30,10:00,...,16:30
                for (Integer s = 0; s < 17; s++) {
                    String timeStr = formatTime(slotHour, slotMin);
                    String key     = dateStr + '|' + timeStr;
                    Boolean isBooked = bookedKeys.contains(key);
                    Map<String, Object> slot = new Map<String, Object>();
                    slot.put('date',          dateStr);
                    slot.put('time',          timeStr);
                    slot.put('isBooked',      isBooked);
                    slot.put('appointmentId', isBooked ? (Object) String.valueOf(keyToApptId.get(key)) : (Object) null);
                    slots.add(slot);
                    // Advance by 30 minutes
                    slotMin += 30;
                    if (slotMin == 60) {
                        slotMin = 0;
                        slotHour += 1;
                    }
                }
            }

            return slots;

        } catch (AuraHandledException ahe) {
            throw ahe;
        } catch (Exception e) {
            throw new AuraHandledException(
                'Error retrieving weekly slots: ' + e.getMessage()
            );
        }
    }

    // ── Private Helpers ────────────────────────────────────────────────────────

    private static String formatDate(Date d) {
        String yr  = String.valueOf(d.year());
        String mo  = d.month()  < 10 ? '0' + d.month()  : String.valueOf(d.month());
        String dy  = d.day()    < 10 ? '0' + d.day()    : String.valueOf(d.day());
        return yr + '-' + mo + '-' + dy;
    }

    private static String formatTime(Integer hr, Integer min) {
        String hrStr  = hr  < 10 ? '0' + hr  : String.valueOf(hr);
        String minStr = min < 10 ? '0' + min : String.valueOf(min);
        return hrStr + ':' + minStr;
    }
}
