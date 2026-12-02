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

        Id nearestDealerId = null;
        Decimal shortestDistance = null;

        for (Dealer__c dealer : dealers) {

            Location customerLocation = Location.newInstance(
                customer.Customer_Location__Latitude__s,
                customer.Customer_Location__Longitude__s
            );

            Location dealerLocation = Location.newInstance(
                dealer.Dealer_Location__Latitude__s,
                dealer.Dealer_Location__Longitude__s
            );

            Decimal distance = Location.getDistance(
                customerLocation,
                dealerLocation,
                'km'
            );

            if (shortestDistance == null ||
                distance < shortestDistance) {

                shortestDistance = distance;
                nearestDealerId = dealer.Id;
            }
        }

        return nearestDealerId;
    }
}