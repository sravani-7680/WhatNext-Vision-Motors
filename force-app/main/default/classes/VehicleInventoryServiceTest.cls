@isTest
private class VehicleInventoryServiceTest {

    private static Vehicle__c createVehicle(String name, Integer stock) {
        Vehicle__c vehicle = new Vehicle__c(Name = name, Model__c = 'M-' + name, Stock_Quantity__c = stock);
        insert vehicle;
        return vehicle;
    }

    private static List<Vehicle_Order__c> buildOrders(Id vehicleId, Integer count, String status) {
        List<Vehicle_Order__c> orders = new List<Vehicle_Order__c>();
        for (Integer i = 0; i < count; i++) {
            orders.add(new Vehicle_Order__c(
                Vehicle__c = vehicleId,
                Order_Date__c = Date.today(),
                Order_Status__c = status
            ));
        }
        return orders;
    }

    private static Decimal stockOf(Id vehicleId) {
        return [SELECT Stock_Quantity__c FROM Vehicle__c WHERE Id = :vehicleId].Stock_Quantity__c;
    }

    // 1. Stock 10, 15 orders in one bulk insert -> only 10 accepted
    @isTest
    static void testBulkInsert15OrdersWithStock10AcceptsOnly10() {
        Vehicle__c vehicle = createVehicle('Bulk15', 10);
        List<Vehicle_Order__c> orders = buildOrders(vehicle.Id, 15, 'Pending');

        Test.startTest();
        List<Database.SaveResult> results = Database.insert(orders, false);
        Test.stopTest();

        Integer accepted = 0;
        Integer rejected = 0;
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                accepted++;
                System.assert(i < 10, 'The first 10 orders must be the accepted ones.');
            } else {
                rejected++;
                System.assert(
                    results[i].getErrors()[0].getMessage().contains('exceeds the available stock'),
                    'Excess orders must be rejected with the insufficient-stock message.'
                );
            }
        }
        System.assertEquals(10, accepted, 'Exactly 10 orders must be accepted.');
        System.assertEquals(5, rejected, 'Exactly 5 orders must be rejected.');
        System.assertEquals(0, stockOf(vehicle.Id), 'Stock must never go below zero.');
        System.assertEquals(10, [SELECT COUNT() FROM Vehicle_Order__c WHERE Vehicle__c = :vehicle.Id AND Inventory_Reserved__c = true]);
        System.assertEquals(10, [SELECT COUNT() FROM Vehicle_Order__c WHERE Vehicle__c = :vehicle.Id]);
    }

    // 1b. All-or-none insert of 15 orders against stock 10 fails as a whole and leaves stock untouched
    @isTest
    static void testBulkInsert15OrdersAllOrNoneRollsBack() {
        Vehicle__c vehicle = createVehicle('AllOrNone', 10);
        List<Vehicle_Order__c> orders = buildOrders(vehicle.Id, 15, 'Pending');

        Boolean failed = false;
        Test.startTest();
        try {
            insert orders;
        } catch (DmlException ex) {
            failed = true;
        }
        Test.stopTest();

        System.assertEquals(true, failed, 'A standard insert of 15 orders must fail.');
        System.assertEquals(10, stockOf(vehicle.Id), 'Stock must be unchanged after the rollback.');
        System.assertEquals(0, [SELECT COUNT() FROM Vehicle_Order__c WHERE Vehicle__c = :vehicle.Id]);
    }

    // 2. Stock 10, exactly 10 orders -> all accepted
    @isTest
    static void testBulkInsertExactly10OrdersWithStock10() {
        Vehicle__c vehicle = createVehicle('Exact10', 10);

        Test.startTest();
        insert buildOrders(vehicle.Id, 10, 'Pending');
        Test.stopTest();

        System.assertEquals(0, stockOf(vehicle.Id));
        System.assertEquals('Out of Stock', [SELECT Availability__c FROM Vehicle__c WHERE Id = :vehicle.Id].Availability__c);
        System.assertEquals(10, [SELECT COUNT() FROM Vehicle_Order__c WHERE Vehicle__c = :vehicle.Id AND Inventory_Reserved__c = true]);
    }

    // Mixed vehicles in one bulk insert are validated per vehicle
    @isTest
    static void testBulkInsertAcrossTwoVehicles() {
        Vehicle__c vehicleA = createVehicle('MixA', 2);
        Vehicle__c vehicleB = createVehicle('MixB', 5);
        List<Vehicle_Order__c> orders = new List<Vehicle_Order__c>();
        orders.addAll(buildOrders(vehicleA.Id, 3, 'Pending'));
        orders.addAll(buildOrders(vehicleB.Id, 3, 'Confirmed'));

        Test.startTest();
        List<Database.SaveResult> results = Database.insert(orders, false);
        Test.stopTest();

        Integer failures = 0;
        for (Database.SaveResult result : results) {
            if (!result.isSuccess()) {
                failures++;
            }
        }
        System.assertEquals(1, failures, 'Only the third order for vehicle A exceeds stock.');
        System.assertEquals(0, stockOf(vehicleA.Id));
        System.assertEquals(2, stockOf(vehicleB.Id));
    }

    // Cancelled orders inserted directly never consume stock
    @isTest
    static void testCancelledOrderInsertDoesNotReserve() {
        Vehicle__c vehicle = createVehicle('CancelIns', 3);

        Test.startTest();
        insert buildOrders(vehicle.Id, 1, 'Cancelled');
        Test.stopTest();

        System.assertEquals(3, stockOf(vehicle.Id));
        System.assertEquals(0, [SELECT COUNT() FROM Vehicle_Order__c WHERE Inventory_Reserved__c = true]);
    }

    // 4. Cancellation restores stock exactly once
    @isTest
    static void testCancellationRestoresStockOnce() {
        Vehicle__c vehicle = createVehicle('Cancel', 10);
        Vehicle_Order__c ord = buildOrders(vehicle.Id, 1, 'Pending')[0];
        insert ord;
        System.assertEquals(9, stockOf(vehicle.Id), 'Stock must drop to 9 when the order is placed.');

        Test.startTest();
        ord.Order_Status__c = 'Cancelled';
        update ord;
        System.assertEquals(10, stockOf(vehicle.Id), 'Stock must return to 10 after cancellation.');

        // Duplicate restoration check: further updates of the cancelled order must not add stock again
        ord.Order_Date__c = Date.today().addDays(1);
        update ord;
        ord.Order_Status__c = 'Cancelled';
        update ord;
        Test.stopTest();

        System.assertEquals(10, stockOf(vehicle.Id), 'Stock must not be restored twice.');
        System.assertEquals(false, [SELECT Inventory_Reserved__c FROM Vehicle_Order__c WHERE Id = :ord.Id].Inventory_Reserved__c);
    }

    // Bulk cancellation restores one unit per order
    @isTest
    static void testBulkCancellationRestoresStock() {
        Vehicle__c vehicle = createVehicle('BulkCancel', 10);
        List<Vehicle_Order__c> orders = buildOrders(vehicle.Id, 6, 'Confirmed');
        insert orders;
        System.assertEquals(4, stockOf(vehicle.Id));

        Test.startTest();
        for (Integer i = 0; i < 4; i++) {
            orders[i].Order_Status__c = 'Cancelled';
        }
        update orders;
        Test.stopTest();

        System.assertEquals(8, stockOf(vehicle.Id));
    }

    // 5. Vehicle reassignment A -> B
    @isTest
    static void testVehicleReassignmentMovesStock() {
        Vehicle__c vehicleA = createVehicle('ReassignA', 5);
        Vehicle__c vehicleB = createVehicle('ReassignB', 5);
        Vehicle_Order__c ord = buildOrders(vehicleA.Id, 1, 'Pending')[0];
        insert ord;
        System.assertEquals(4, stockOf(vehicleA.Id));

        Test.startTest();
        ord.Vehicle__c = vehicleB.Id;
        update ord;
        Test.stopTest();

        System.assertEquals(5, stockOf(vehicleA.Id), 'Vehicle A stock must increase.');
        System.assertEquals(4, stockOf(vehicleB.Id), 'Vehicle B stock must decrease.');
        System.assertEquals(true, [SELECT Inventory_Reserved__c FROM Vehicle_Order__c WHERE Id = :ord.Id].Inventory_Reserved__c);
    }

    // Reassignment to a vehicle without stock is rejected and nothing moves
    @isTest
    static void testVehicleReassignmentToOutOfStockVehicleIsRejected() {
        Vehicle__c vehicleA = createVehicle('RejA', 5);
        Vehicle__c vehicleB = createVehicle('RejB', 0);
        Vehicle_Order__c ord = buildOrders(vehicleA.Id, 1, 'Pending')[0];
        insert ord;

        Test.startTest();
        ord.Vehicle__c = vehicleB.Id;
        Database.SaveResult result = Database.update(ord, false);
        Test.stopTest();

        System.assertEquals(false, result.isSuccess());
        System.assertEquals(4, stockOf(vehicleA.Id));
        System.assertEquals(0, stockOf(vehicleB.Id));
    }

    // 6. Cancelled order reactivated -> stock reserved again
    @isTest
    static void testCancelledOrderReactivationReservesStockAgain() {
        Vehicle__c vehicle = createVehicle('React', 10);
        Vehicle_Order__c ord = buildOrders(vehicle.Id, 1, 'Pending')[0];
        insert ord;

        ord.Order_Status__c = 'Cancelled';
        update ord;
        System.assertEquals(10, stockOf(vehicle.Id));

        Test.startTest();
        ord.Order_Status__c = 'Pending';
        update ord;
        System.assertEquals(9, stockOf(vehicle.Id), 'Reactivation must reserve a unit again.');

        // Duplicate deduction check
        ord.Order_Date__c = Date.today().addDays(2);
        update ord;
        Test.stopTest();

        System.assertEquals(9, stockOf(vehicle.Id), 'Stock must not be deducted twice.');
        System.assertEquals(true, [SELECT Inventory_Reserved__c FROM Vehicle_Order__c WHERE Id = :ord.Id].Inventory_Reserved__c);
    }

    // Reactivation is refused when the unit has meanwhile been sold to someone else
    @isTest
    static void testReactivationWithoutStockIsRejected() {
        Vehicle__c vehicle = createVehicle('ReactNoStock', 1);
        Vehicle_Order__c first = buildOrders(vehicle.Id, 1, 'Pending')[0];
        insert first;
        first.Order_Status__c = 'Cancelled';
        update first;
        insert buildOrders(vehicle.Id, 1, 'Pending'); // takes the freed unit
        System.assertEquals(0, stockOf(vehicle.Id));

        Test.startTest();
        first.Order_Status__c = 'Pending';
        Database.SaveResult result = Database.update(first, false);
        Test.stopTest();

        System.assertEquals(false, result.isSuccess());
        System.assertEquals('Cancelled', [SELECT Order_Status__c FROM Vehicle_Order__c WHERE Id = :first.Id].Order_Status__c);
        System.assertEquals(0, stockOf(vehicle.Id));
    }

    // Unrelated edits of a waitlisted (unreserved) Pending order are not blocked and do not touch stock
    @isTest
    static void testUnrelatedEditOfWaitlistedOrderDoesNotChangeStock() {
        Vehicle__c vehicle = createVehicle('Waitlist', 1);
        Vehicle_Order__c ord = buildOrders(vehicle.Id, 1, 'Pending')[0];
        insert ord;
        ord.Inventory_Reserved__c = false; // released -> stock back to 1
        update ord;
        System.assertEquals(1, stockOf(vehicle.Id));

        Test.startTest();
        ord.Order_Date__c = Date.today().addDays(3);
        update ord;
        Test.stopTest();

        System.assertEquals(1, stockOf(vehicle.Id));
        System.assertEquals(false, [SELECT Inventory_Reserved__c FROM Vehicle_Order__c WHERE Id = :ord.Id].Inventory_Reserved__c);
    }

    // Re-fired updates (workflow / flow field updates) must not apply the stock delta twice
    @isTest
    static void testRepeatedAfterUpdateForSameStateAppliesDeltaOnce() {
        Vehicle__c vehicle = createVehicle('Guard', 10);
        Vehicle_Order__c ord = buildOrders(vehicle.Id, 1, 'Pending')[0];
        insert ord;
        System.assertEquals(9, stockOf(vehicle.Id));

        Vehicle_Order__c oldState = [SELECT Id, Vehicle__c, Order_Status__c, Inventory_Reserved__c FROM Vehicle_Order__c WHERE Id = :ord.Id];
        Vehicle_Order__c newState = oldState.clone(true, true, false, false);
        newState.Order_Status__c = 'Cancelled';
        newState.Inventory_Reserved__c = false;
        Map<Id, Vehicle_Order__c> oldMap = new Map<Id, Vehicle_Order__c>{ oldState.Id => oldState };

        Test.startTest();
        VehicleInventoryService.applyStockChangesOnUpdate(new List<Vehicle_Order__c>{ newState }, oldMap);
        VehicleInventoryService.applyStockChangesOnUpdate(new List<Vehicle_Order__c>{ newState }, oldMap);
        Test.stopTest();

        System.assertEquals(10, stockOf(vehicle.Id), 'The same transition must be applied only once per transaction.');
    }

    // The bypass flag (used by the backfill script) leaves stock alone
    @isTest
    static void testBypassDoesNotTouchStock() {
        Vehicle__c vehicle = createVehicle('Bypass', 5);

        Test.startTest();
        VehicleInventoryService.bypass = true;
        insert buildOrders(vehicle.Id, 2, 'Pending');
        VehicleInventoryService.bypass = false;
        Test.stopTest();

        System.assertEquals(5, stockOf(vehicle.Id));
    }

    // Null / empty input is handled
    @isTest
    static void testNullSafeEntryPoints() {
        VehicleInventoryService.reserveOnInsert(null);
        VehicleInventoryService.reserveOnUpdate(null, null);
        VehicleInventoryService.applyStockChangesOnInsert(null);
        VehicleInventoryService.applyStockChangesOnUpdate(null, null);
        System.assertEquals(false, VehicleInventoryService.isReserving(null));
        System.assertEquals(false, VehicleInventoryService.isReserving(new Vehicle_Order__c(Order_Status__c = 'Pending')));
    }
}