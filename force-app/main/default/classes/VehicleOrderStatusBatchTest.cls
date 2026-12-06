@isTest
public class VehicleOrderStatusBatchTest {

    @isTest
    static void testOrderStatusUpdateAndCancelledPreserved() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Batch Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 5
        );
        insert vehicle;

        Vehicle_Order__c pendingOrder = new Vehicle_Order__c(
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Pending'
        );

        Vehicle_Order__c cancelledOrder = new Vehicle_Order__c(
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Cancelled'
        );

        insert new List<Vehicle_Order__c>{ pendingOrder, cancelledOrder };

        Test.startTest();
        Database.executeBatch(new VehicleOrderStatusBatch(), 200);
        Test.stopTest();

        Map<Id, Vehicle_Order__c> updatedOrders = new Map<Id, Vehicle_Order__c>([
            SELECT Id, Order_Status__c
            FROM Vehicle_Order__c
            WHERE Id IN :new List<Id>{ pendingOrder.Id, cancelledOrder.Id }
        ]);

        System.assertEquals(
            'Confirmed',
            updatedOrders.get(pendingOrder.Id).Order_Status__c,
            'Pending order should be confirmed when vehicle stock is available.'
        );
        System.assertEquals(
            'Cancelled',
            updatedOrders.get(cancelledOrder.Id).Order_Status__c,
            'Cancelled order status should remain Cancelled.'
        );
    }
}
