public class VehicleOrderTriggerHandler {

    // Validate vehicle stock
    public static void validateStock(List<Vehicle_Order__c> orders) {

        Set<Id> vehicleIds = new Set<Id>();

        for (Vehicle_Order__c ord : orders) {
            if (ord.Vehicle__c != null) {
                vehicleIds.add(ord.Vehicle__c);
            }
        }

        Map<Id, Vehicle__c> vehicles = new Map<Id, Vehicle__c>([
            SELECT Id, Model__c, Stock_Quantity__c
            FROM Vehicle__c
            WHERE Id IN :vehicleIds
        ]);

        for (Vehicle_Order__c ord : orders) {
            if (ord.Vehicle__c != null) {

                Vehicle__c vehicle = vehicles.get(ord.Vehicle__c);

                if (vehicle == null ||
                    vehicle.Stock_Quantity__c == null ||
                    vehicle.Stock_Quantity__c <= 0) {

                    ord.addError(
                        'Order cannot be placed. This vehicle is out of stock.'
                    );
                }
            }
        }
    }

    // Automatically assign nearest dealer
    public static void assignNearestDealer(List<Vehicle_Order__c> orders) {

        Set<Id> customerIds = new Set<Id>();

        for (Vehicle_Order__c ord : orders) {
            if (ord.Customer__c != null) {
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

        for (Vehicle_Order__c ord : orders) {

            if (ord.Customer__c == null) {
                continue;
            }

            Account customer = customers.get(ord.Customer__c);

            Id nearestDealerId =
                NearestDealerAssignment.findNearestDealer(customer);

            if (nearestDealerId != null) {
                ord.Dealer__c = nearestDealerId;
            }
        }
    }
}