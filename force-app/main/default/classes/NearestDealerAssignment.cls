public class NearestDealerAssignment {

    public static Id findNearestDealer(Account customer) {
        if (customer == null ||
            customer.Customer_Location__Latitude__s == null ||
            customer.Customer_Location__Longitude__s == null) {
            return null;
        }

        List<Dealer__c> dealers = [
            SELECT Id, Name,
                   Dealer_Location__Latitude__s,
                   Dealer_Location__Longitude__s
            FROM Dealer__c
            WHERE Dealer_Location__Latitude__s != null
            AND Dealer_Location__Longitude__s != null
        ];

        return findNearestDealer(customer, dealers);
    }

    // Bulk-safe overload that reuses a pre-queried dealer list across trigger records.
    public static Id findNearestDealer(Account customer, List<Dealer__c> dealers) {
        if (customer == null ||
            customer.Customer_Location__Latitude__s == null ||
            customer.Customer_Location__Longitude__s == null ||
            dealers == null ||
            dealers.isEmpty()) {
            return null;
        }

        Location customerLocation = Location.newInstance(
            customer.Customer_Location__Latitude__s,
            customer.Customer_Location__Longitude__s
        );

        Id nearestDealerId = null;
        Decimal shortestDistance = null;

        for (Dealer__c dealer : dealers) {
            if (dealer.Dealer_Location__Latitude__s == null ||
                dealer.Dealer_Location__Longitude__s == null) {
                continue;
            }

            Location dealerLocation = Location.newInstance(
                dealer.Dealer_Location__Latitude__s,
                dealer.Dealer_Location__Longitude__s
            );

            Decimal distance = Location.getDistance(
                customerLocation,
                dealerLocation,
                'km'
            );

            if (distance != null && (shortestDistance == null || distance < shortestDistance)) {
                shortestDistance = distance;
                nearestDealerId = dealer.Id;
            }
        }

        return nearestDealerId;
    }
}
