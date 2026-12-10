public class VehicleOrderTriggerHandler {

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
}