@isTest
public class VehicleOrderStatusBatchTest {

    @isTest
    static void testOrderStatusUpdate() {

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Batch Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 5
        );

        insert vehicle;

        Vehicle_Order__c orderRecord =
            new Vehicle_Order__c(
                Vehicle__c = vehicle.Id,
                Order_Date__c = Date.today(),
                Order_Status__c = 'Pending'
            );

        insert orderRecord;

        Test.startTest();

        Database.executeBatch(
            new VehicleOrderStatusBatch(),
            200
        );

        Test.stopTest();

        Vehicle_Order__c updatedOrder = [
            SELECT Order_Status__c
            FROM Vehicle_Order__c
            WHERE Id = :orderRecord.Id
        ];

        System.assertEquals(
            'Confirmed',
            updatedOrder.Order_Status__c,
            'An order should be confirmed when vehicle stock is available.'
        );
    }
}