@isTest
public class VehicleOrderTriggerHandlerTest {

    @isTest
    static void testOutOfStockOrderInsertBlocked() {
        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Test Vehicle',
            Model__c = 'Test Model',
            Stock_Quantity__c = 0
        );
        insert vehicle;

        Vehicle__c insertedVehicle = [
            SELECT Availability__c
            FROM Vehicle__c
            WHERE Id = :vehicle.Id
        ];
        System.assertEquals('Out of Stock', insertedVehicle.Availability__c, 'Availability should default to Out of Stock on insert.');

        Vehicle_Order__c orderRecord = new Vehicle_Order__c(
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Pending'
        );

        Test.startTest();
        Boolean threwValidation = false;
        try {
            insert orderRecord;
        } catch (DmlException ex) {
            threwValidation = ex.getMessage().contains('Order cannot be placed. This vehicle is out of stock.');
        }
        Test.stopTest();

        System.assertEquals(true, threwValidation, 'Out-of-stock vehicles should block order insert.');
    }

    @isTest
    static void testNoCustomerAssignment() {
        Vehicle_Order__c orderRecord = new Vehicle_Order__c();

        Test.startTest();
        VehicleOrderTriggerHandler.assignNearestDealer(new List<Vehicle_Order__c>{ orderRecord });
        Test.stopTest();

        System.assertEquals(null, orderRecord.Dealer__c);
    }

    @isTest
    static void testValidOrderAssignsNearestDealerAndDecrementsStock() {
        Account customer = new Account(
            Name = 'Order Customer',
            Customer_Location__Latitude__s = 14.6810,
            Customer_Location__Longitude__s = 77.6000
        );
        insert customer;

        Dealer__c nearDealer = new Dealer__c(
            Name = 'Near Dealer',
            Dealer_Location__Latitude__s = 14.6819,
            Dealer_Location__Longitude__s = 77.6006
        );
        Dealer__c farDealer = new Dealer__c(
            Name = 'Far Dealer',
            Dealer_Location__Latitude__s = 16.0000,
            Dealer_Location__Longitude__s = 79.0000
        );
        insert new List<Dealer__c>{ nearDealer, farDealer };

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Vision EV',
            Model__c = 'V1',
            Stock_Quantity__c = 1
        );
        insert vehicle;

        Vehicle_Order__c orderRecord = new Vehicle_Order__c(
            Customer__c = customer.Id,
            Vehicle__c = vehicle.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Pending'
        );

        Test.startTest();
        insert orderRecord;
        Test.stopTest();

        Vehicle_Order__c insertedOrder = [
            SELECT Dealer__c
            FROM Vehicle_Order__c
            WHERE Id = :orderRecord.Id
        ];
        Vehicle__c updatedVehicle = [
            SELECT Stock_Quantity__c, Availability__c
            FROM Vehicle__c
            WHERE Id = :vehicle.Id
        ];

        System.assertEquals(nearDealer.Id, insertedOrder.Dealer__c, 'Nearest dealer should be assigned automatically.');
        System.assertEquals(0, updatedVehicle.Stock_Quantity__c, 'Stock should decrement when an order is placed.');
        System.assertEquals('Out of Stock', updatedVehicle.Availability__c, 'Availability should update to Out of Stock at zero.');
    }

    @isTest
    static void testBulkOrderInsertGovernorSafety() {
        Account customer = new Account(
            Name = 'Bulk Customer',
            Customer_Location__Latitude__s = 14.6810,
            Customer_Location__Longitude__s = 77.6000
        );
        insert customer;

        Dealer__c dealer = new Dealer__c(
            Name = 'Bulk Dealer',
            Dealer_Location__Latitude__s = 14.6819,
            Dealer_Location__Longitude__s = 77.6006
        );
        insert dealer;

        Vehicle__c vehicle = new Vehicle__c(
            Name = 'Bulk EV',
            Model__c = 'B1',
            Stock_Quantity__c = 150
        );
        insert vehicle;

        List<Vehicle_Order__c> orders = new List<Vehicle_Order__c>();
        for (Integer i = 0; i < 120; i++) {
            orders.add(new Vehicle_Order__c(
                Customer__c = customer.Id,
                Vehicle__c = vehicle.Id,
                Order_Date__c = Date.today(),
                Order_Status__c = 'Pending'
            ));
        }

        Test.startTest();
        insert orders;
        System.assert(Limits.getQueries() < 100, 'Bulk insert must not exhaust SOQL limits.');
        Test.stopTest();

        Vehicle__c updatedVehicle = [
            SELECT Stock_Quantity__c
            FROM Vehicle__c
            WHERE Id = :vehicle.Id
        ];
        System.assertEquals(30, updatedVehicle.Stock_Quantity__c, 'Stock should decrement by 120.');
    }

    @isTest
    static void testOrderUpdateRevalidatesVehicle() {
        Vehicle__c inStock = new Vehicle__c(Name = 'InStock EV', Model__c = 'M1', Stock_Quantity__c = 2);
        Vehicle__c outStock = new Vehicle__c(Name = 'OutStock EV', Model__c = 'M2', Stock_Quantity__c = 0);
        insert new List<Vehicle__c>{ inStock, outStock };

        Vehicle_Order__c ord = new Vehicle_Order__c(
            Vehicle__c = inStock.Id,
            Order_Date__c = Date.today(),
            Order_Status__c = 'Pending'
        );
        insert ord;

        ord.Vehicle__c = outStock.Id;

        Test.startTest();
        Boolean threwError = false;
        try {
            update ord;
        } catch (DmlException ex) {
            threwError = ex.getMessage().contains('Order cannot be placed. This vehicle is out of stock.');
        }
        Test.stopTest();

        System.assertEquals(true, threwError, 'Reassigning an order to an out-of-stock vehicle should fail.');
    }
}
