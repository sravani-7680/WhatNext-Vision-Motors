@isTest
public class TestDriveReminderBatchTest {

    @isTest
    static void testReminderBatch() {

        Contact customer = new Contact(
            LastName = 'Test Customer',
            Email = 'testcustomer@example.com'
        );
        insert customer;

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Reminder Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 5
        );
        insert vehicle;

        Test_Drive__c testDrive = new Test_Drive__c(
            Customer__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Scheduled_Date__c = System.now().addHours(2),
            Status__c = 'Scheduled',
            Reminder_Sent__c = false
        );
        insert testDrive;

        Test.startTest();

        Database.executeBatch(
            new TestDriveReminderBatch(),
            200
        );

        Test.stopTest();

        Test_Drive__c updatedTestDrive = [
            SELECT Reminder_Sent__c
            FROM Test_Drive__c
            WHERE Id = :testDrive.Id
        ];

        System.assertEquals(
            true,
            updatedTestDrive.Reminder_Sent__c,
            'Reminder should be marked as sent.'
        );
    }
}