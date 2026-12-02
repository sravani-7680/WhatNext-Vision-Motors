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
}