public class VehicleOrderTriggerHandler {

    // Validate vehicle stock before order creation or vehicle reassignment
    public static void validateStock(List<Vehicle_Order__c> orders) {
        Set<Id> vehicleIds = new Set<Id>();

        for (Vehicle_Order__c ord : orders) {
            if (ord.Vehicle__c != null && ord.Order_Status__c != 'Cancelled') {
                vehicleIds.add(ord.Vehicle__c);
            }
        }

        if (vehicleIds.isEmpty()) {
            return;
        }

        Map<Id, Vehicle__c> vehicles = new Map<Id, Vehicle__c>([
            SELECT Id, Model__c, Stock_Quantity__c
            FROM Vehicle__c
            WHERE Id IN :vehicleIds
        ]);

        for (Vehicle_Order__c ord : orders) {
            if (ord.Vehicle__c != null && ord.Order_Status__c != 'Cancelled') {
                Vehicle__c vehicle = vehicles.get(ord.Vehicle__c);

                if (vehicle == null ||
                    vehicle.Stock_Quantity__c == null ||
                    vehicle.Stock_Quantity__c <= 0) {
                    ord.addError('Order cannot be placed. This vehicle is out of stock.');
                }
            }
        }
    }

    // Automatically assign nearest dealer using bulkified queries
    public static void assignNearestDealer(List<Vehicle_Order__c> orders) {
        Set<Id> customerIds = new Set<Id>();

        for (Vehicle_Order__c ord : orders) {
            if (ord.Customer__c != null && ord.Dealer__c == null) {
                customerIds.add(ord.Customer__c);
            }
        }

        if (customerIds.isEmpty()) {
            return;
        }

        Map<Id, Account> customers = new Map<Id, Account>([
            SELECT Id,
                   Customer_Location__Latitude__s,
                   Customer_Location__Longitude__s
            FROM Account
            WHERE Id IN :customerIds
        ]);

        List<Dealer__c> dealers = [
            SELECT Id, Name,
                   Dealer_Location__Latitude__s,
                   Dealer_Location__Longitude__s
            FROM Dealer__c
            WHERE Dealer_Location__Latitude__s != null
            AND Dealer_Location__Longitude__s != null
        ];

        if (dealers.isEmpty()) {
            return;
        }

        for (Vehicle_Order__c ord : orders) {
            if (ord.Customer__c == null || ord.Dealer__c != null) {
                continue;
            }

            Account customer = customers.get(ord.Customer__c);
            Id nearestDealerId = NearestDealerAssignment.findNearestDealer(customer, dealers);

            if (nearestDealerId != null) {
                ord.Dealer__c = nearestDealerId;
            }
        }
    }

    // Decrement vehicle stock after valid orders are inserted
    public static void decrementStockOnOrder(List<Vehicle_Order__c> orders) {
        Map<Id, Integer> orderCountByVehicle = new Map<Id, Integer>();

        for (Vehicle_Order__c ord : orders) {
            if (ord.Vehicle__c != null && ord.Order_Status__c != 'Cancelled') {
                Integer currentCount = orderCountByVehicle.get(ord.Vehicle__c);
                orderCountByVehicle.put(ord.Vehicle__c, currentCount == null ? 1 : currentCount + 1);
            }
        }

        if (orderCountByVehicle.isEmpty()) {
            return;
        }

        List<Vehicle__c> vehiclesToUpdate = new List<Vehicle__c>();
        for (Vehicle__c vehicle : [
            SELECT Id, Stock_Quantity__c
            FROM Vehicle__c
            WHERE Id IN :orderCountByVehicle.keySet()
        ]) {
            if (vehicle.Stock_Quantity__c != null) {
                Integer orderedQty = orderCountByVehicle.get(vehicle.Id);
                Decimal remainingStock = Math.max(0, vehicle.Stock_Quantity__c - orderedQty);
                vehiclesToUpdate.add(new Vehicle__c(
                    Id = vehicle.Id,
                    Stock_Quantity__c = remainingStock
                ));
            }
        }

        if (!vehiclesToUpdate.isEmpty()) {
            update vehiclesToUpdate;
        }
    }
}
