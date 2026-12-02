@isTest
public class VehicleOrderTriggerHandlerTest {

    @isTest
    static void testOutOfStockVehicle() {

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 0
        );

        insert vehicle;

        Vehicle_Order__c orderRecord =
            new Vehicle_Order__c(
                Vehicle__c = vehicle.Id
            );

        Test.startTest();

        VehicleOrderTriggerHandler.validateStock(
            new List<Vehicle_Order__c>{orderRecord}
        );

        Test.stopTest();

        System.assertEquals(
            true,
            orderRecord.hasErrors(),
            'Out-of-stock vehicles should not allow orders.'
        );
    }

    @isTest
    static void testNoCustomerAssignment() {

        Vehicle_Order__c orderRecord =
            new Vehicle_Order__c();

        Test.startTest();

        VehicleOrderTriggerHandler.assignNearestDealer(
            new List<Vehicle_Order__c>{orderRecord}
        );

        Test.stopTest();

        System.assertEquals(
            null,
            orderRecord.Dealer__c
        );
    }
}