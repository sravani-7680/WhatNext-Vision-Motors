@isTest
public class VehicleStockAlertBatchTest {

    @isTest
    static void testLowStockAlert() {

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Low Stock Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 1,
            Low_Stock_Threshold__c = 2,
            Low_Stock_Alert_Sent__c = false
        );

        insert vehicle;

        Test.startTest();

        Database.executeBatch(
            new VehicleStockAlertBatch(),
            200
        );

        Test.stopTest();

        Vehicle__c updatedVehicle = [
            SELECT Low_Stock_Alert_Sent__c
            FROM Vehicle__c
            WHERE Id = :vehicle.Id
        ];

        System.assertEquals(
            true,
            updatedVehicle.Low_Stock_Alert_Sent__c,
            'Low-stock vehicle should be marked as alerted.'
        );
    }

    // A vehicle whose stock is above the threshold must not be alerted
    @isTest
    static void testNoAlertWhenStockAboveThreshold() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Healthy Stock Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 10,
            Low_Stock_Threshold__c = 2
        );
        insert vehicle;

        Test.startTest();
        Database.executeBatch(new VehicleStockAlertBatch(), 200);
        Test.stopTest();

        System.assertEquals(
            false,
            [SELECT Low_Stock_Alert_Sent__c FROM Vehicle__c WHERE Id = :vehicle.Id].Low_Stock_Alert_Sent__c,
            'Vehicle with enough stock must not be alerted.'
        );
    }

    // Scheduler: unique job name so the test never clashes with the real scheduled job
    @isTest
    static void testSchedulerRunsBatch() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Scheduler Low Stock Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 0,
            Low_Stock_Threshold__c = 3
        );
        insert vehicle;

        Test.startTest();
        String jobId = System.schedule(
            'VehicleStockAlertSchedulerTest',
            '0 0 1 * * ?',
            new VehicleStockAlertScheduler()
        );
        Test.stopTest();

        System.assertNotEquals(null, jobId);
    }
}