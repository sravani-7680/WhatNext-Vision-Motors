@isTest
public class TestDriveReminderBatchTest {

    private static Contact createCustomer(String email) {
        Contact customer = new Contact(LastName = 'Test Customer', Email = email);
        insert customer;
        return customer;
    }

    private static Vehicle__c createVehicle() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Reminder Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 5
        );
        insert vehicle;
        return vehicle;
    }

    // The validation rule only allows NEW test drives in the future, so create it for tomorrow
    // and move it to the wanted moment with an update (the rule applies to inserts only).
    private static Test_Drive__c createTestDrive(Contact customer, Vehicle__c vehicle, Datetime scheduledAt, String status) {
        Test_Drive__c testDrive = new Test_Drive__c(
            Customer__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Scheduled_Date__c = Datetime.newInstance(Date.today().addDays(1), Time.newInstance(12, 0, 0, 0)),
            Status__c = status,
            Reminder_Sent__c = false
        );
        insert testDrive;
        testDrive.Scheduled_Date__c = scheduledAt;
        update testDrive;
        return testDrive;
    }

    private static Datetime onDay(Integer dayOffset, Integer hour, Integer minute) {
        return Datetime.newInstance(Date.today().addDays(dayOffset), Time.newInstance(hour, minute, 0, 0));
    }

    private static Boolean reminderSent(Id testDriveId) {
        return [SELECT Reminder_Sent__c FROM Test_Drive__c WHERE Id = :testDriveId].Reminder_Sent__c;
    }

    private static void runBatch() {
        Test.startTest();
        Database.executeBatch(new TestDriveReminderBatch(), 200);
        Test.stopTest();
    }

    // 7. Test drive scheduled tomorrow -> reminder sent (also the original functionality)
    @isTest
    static void testReminderBatch() {
        Contact customer = createCustomer('testcustomer@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c testDrive = createTestDrive(customer, vehicle, onDay(1, 10, 0), 'Scheduled');

        runBatch();

        System.assertEquals(true, reminderSent(testDrive.Id), 'Reminder should be marked as sent.');
    }

    // Boundaries of the next calendar day: 00:00 and 23:59 are in, the following midnight is out
    @isTest
    static void testTomorrowDateBoundaries() {
        Contact customer = createCustomer('boundary@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c tomorrowStart = createTestDrive(customer, vehicle, onDay(1, 0, 0), 'Scheduled');
        Test_Drive__c tomorrowEnd = createTestDrive(customer, vehicle, onDay(1, 23, 59), 'Scheduled');
        Test_Drive__c dayAfter = createTestDrive(customer, vehicle, onDay(2, 0, 0), 'Scheduled');

        runBatch();

        System.assertEquals(true, reminderSent(tomorrowStart.Id), 'Tomorrow 00:00 is inside the window.');
        System.assertEquals(true, reminderSent(tomorrowEnd.Id), 'Tomorrow 23:59 is inside the window.');
        System.assertEquals(false, reminderSent(dayAfter.Id), 'The day after tomorrow 00:00 is outside the window.');
    }

    // 8. Test drive scheduled today -> no reminder (not "one day before")
    @isTest
    static void testTestDriveToday() {
        Contact customer = createCustomer('today@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c today = createTestDrive(customer, vehicle, onDay(0, 0, 30), 'Scheduled');
        Test_Drive__c laterToday = createTestDrive(customer, vehicle, onDay(0, 23, 59), 'Scheduled');

        runBatch();

        System.assertEquals(false, reminderSent(today.Id), 'A drive scheduled today must not be reminded.');
        System.assertEquals(false, reminderSent(laterToday.Id), 'A drive scheduled today must not be reminded.');
    }

    // 9. Duplicate reminder prevention
    @isTest
    static void testNoDuplicateReminder() {
        Contact customer = createCustomer('dup@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c testDrive = createTestDrive(customer, vehicle, onDay(1, 15, 0), 'Scheduled');

        runBatch();
        System.assertEquals(true, reminderSent(testDrive.Id));

        // Second daily run (a test method may call Test.startTest() only once, so execute() is called
        // directly): the drive is already reminded, so no second e-mail is sent
        List<Test_Drive__c> scope = [
            SELECT Id, Name, Scheduled_Date__c, Status__c, Reminder_Sent__c, Customer__c,
                   Customer__r.Name, Customer__r.Email, Vehicle__r.Name
            FROM Test_Drive__c WHERE Id = :testDrive.Id
        ];
        new TestDriveReminderBatch().execute(null, scope);
        System.assertEquals(0, Limits.getEmailInvocations(), 'No second reminder e-mail may be sent.');
        System.assertEquals(true, reminderSent(testDrive.Id));
        System.assertEquals(
            0,
            [SELECT COUNT() FROM Test_Drive__c WHERE Id = :testDrive.Id AND Reminder_Sent__c = false],
            'A reminded drive must not be reset or selected again.'
        );
    }

    // A record flagged by a concurrent run between start() and execute() is not mailed again
    @isTest
    static void testExecuteSkipsAlreadyRemindedRecords() {
        Contact customer = createCustomer('race@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c testDrive = createTestDrive(customer, vehicle, onDay(1, 9, 0), 'Scheduled');

        List<Test_Drive__c> scope = [
            SELECT Id, Name, Scheduled_Date__c, Status__c, Reminder_Sent__c, Customer__c,
                   Customer__r.Name, Customer__r.Email, Vehicle__r.Name
            FROM Test_Drive__c WHERE Id = :testDrive.Id
        ];
        update new Test_Drive__c(Id = testDrive.Id, Reminder_Sent__c = true);

        Test.startTest();
        new TestDriveReminderBatch().execute(null, scope);
        Integer emailsSent = Limits.getEmailInvocations();
        Test.stopTest();

        System.assertEquals(0, emailsSent, 'No e-mail may be sent for an already reminded drive.');
    }

    // Missing e-mail address -> skipped, not flagged, batch does not fail
    @isTest
    static void testCustomerWithoutEmailIsSkipped() {
        Contact noEmail = createCustomer(null);
        Contact withEmail = createCustomer('has.email@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c skipped = createTestDrive(noEmail, vehicle, onDay(1, 11, 0), 'Scheduled');
        Test_Drive__c sent = createTestDrive(withEmail, vehicle, onDay(1, 11, 30), 'Scheduled');

        runBatch();

        System.assertEquals(false, reminderSent(skipped.Id), 'No e-mail address: no reminder, not flagged.');
        System.assertEquals(true, reminderSent(sent.Id), 'Other drives in the same run are still reminded.');
    }

    // Completed / Cancelled test drives are not reminded
    @isTest
    static void testNonScheduledStatusesAreIgnored() {
        Contact customer = createCustomer('status@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c cancelled = createTestDrive(customer, vehicle, onDay(1, 10, 0), 'Cancelled');
        Test_Drive__c completed = createTestDrive(customer, vehicle, onDay(1, 10, 30), 'Completed');

        runBatch();

        System.assertEquals(false, reminderSent(cancelled.Id));
        System.assertEquals(false, reminderSent(completed.Id));
    }

    // The base date constructor shifts the window (used for re-runs)
    @isTest
    static void testBaseDateConstructorShiftsWindow() {
        Contact customer = createCustomer('base@example.com');
        Vehicle__c vehicle = createVehicle();
        Test_Drive__c inTwoDays = createTestDrive(customer, vehicle, onDay(2, 10, 0), 'Scheduled');

        Test.startTest();
        Database.executeBatch(new TestDriveReminderBatch(Date.today().addDays(1)), 200);
        Test.stopTest();

        System.assertEquals(true, reminderSent(inTwoDays.Id));
    }

    // Scheduler: runs daily at 08:00.
    // A unique job name is used so the test still passes when the real production job
    // ("Test Drive Reminder - Daily 8 AM") is already scheduled in the org.
    @isTest
    static void testSchedulerIsDailyAt8AM() {
        String testJobName = TestDriveReminderScheduler.JOB_NAME + ' (Unit Test)';

        Test.startTest();
        Id jobId = TestDriveReminderScheduler.scheduleDaily(testJobName);
        Test.stopTest();

        CronTrigger trigger1 = [SELECT CronExpression, CronJobDetail.Name FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals('0 0 8 * * ?', trigger1.CronExpression);
        System.assertEquals(testJobName, trigger1.CronJobDetail.Name);
        System.assertEquals('0 0 8 * * ?', TestDriveReminderScheduler.CRON_EXPRESSION);
    }
}
