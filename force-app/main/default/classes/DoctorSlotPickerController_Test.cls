@isTest
private class DoctorSlotPickerController_Test {

    @TestSetup
    static void setup() {
        Patient__c pat = new Patient__c(
            Name = 'Test Patient',
            Phone_Number__c = '+10000000001'
        );
        insert pat;

        Doctor__c doc = new Doctor__c(
            Name = 'Dr Slot',
            License_Number__c = 'LIC002',
            Specialization__c = 'General_Medicine',
            Availability_Status__c = 'Available'
        );
        insert doc;

        Appointment__c appt = new Appointment__c(
            Patient__c = pat.Id,
            Doctor__c = doc.Id,
            Appointment_Date__c = Date.today().addDays(1),
            Appointment_Time__c = '09:00',
            Status__c = 'Confirmed',
            Consultation_Type__c = 'OPD'
        );
        insert appt;
    }

    private static Date getMondayOfWeek(Date d) {
        Integer dow = Math.mod(Date.newInstance(1900, 1, 7).daysBetween(d), 7);
        return d.addDays(-dow);
    }

    private static String dateToString(Date d) {
        Integer yr = d.year();
        Integer mo = d.month();
        Integer dy = d.day();
        String moStr = mo < 10 ? '0' + mo : String.valueOf(mo);
        String dyStr = dy < 10 ? '0' + dy : String.valueOf(dy);
        return yr + '-' + moStr + '-' + dyStr;
    }

    @isTest
    static void getWeeklySlots_returnsSlots() {
        Doctor__c doc = [SELECT Id FROM Doctor__c WHERE License_Number__c = 'LIC002' LIMIT 1];
        Date weekStart = getMondayOfWeek(Date.today().addDays(1));
        String weekStartStr = dateToString(weekStart);

        Test.startTest();
        List<Map<String, Object>> slots = DoctorSlotPickerController.getWeeklySlots(doc.Id, weekStartStr);
        Test.stopTest();

        Assert.isTrue(slots != null && slots.size() > 0, 'Should return a non-empty list of slots');
        Assert.areEqual(85, slots.size(), 'Should return exactly 85 slots for the week');
    }

    @isTest
    static void getWeeklySlots_marksBookedSlot() {
        Doctor__c doc = [SELECT Id FROM Doctor__c WHERE License_Number__c = 'LIC002' LIMIT 1];
        Date targetDate = Date.today().addDays(1);
        Date weekStart = getMondayOfWeek(targetDate);
        String weekStartStr = dateToString(weekStart);

        Test.startTest();
        List<Map<String, Object>> slots = DoctorSlotPickerController.getWeeklySlots(doc.Id, weekStartStr);
        Test.stopTest();

        Map<String, Object> bookedSlot = null;
        String targetDateStr = dateToString(targetDate);
        for (Map<String, Object> slot : slots) {
            Object slotDate = slot.get('date');
            Object slotTime = slot.get('time');
            if (slotDate != null && slotTime != null
                    && String.valueOf(slotDate) == targetDateStr
                    && String.valueOf(slotTime) == '09:00') {
                bookedSlot = slot;
                break;
            }
        }

        Assert.isNotNull(bookedSlot, 'Should find a slot matching targetDate at 09:00');
        Assert.isTrue((Boolean) bookedSlot.get('isBooked'), 'The 09:00 slot on target date should be marked isBooked = true');
    }
}
