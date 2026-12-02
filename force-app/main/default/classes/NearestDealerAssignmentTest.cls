@isTest
public class NearestDealerAssignmentTest {

    @isTest
    static void testNullCustomer() {

        Id result =
            NearestDealerAssignment.findNearestDealer(null);

        System.assertEquals(null, result);
    }

    @isTest
    static void testCustomerWithoutLocation() {

        Account customer = new Account(
            Name = 'Test Customer'
        );

        insert customer;

        Id result =
            NearestDealerAssignment.findNearestDealer(customer);

        System.assertEquals(null, result);
    }

    @isTest
    static void testNearestDealerWithLocation() {

        Account customer = new Account(
            Name = 'Customer With Location',
            Customer_Location__Latitude__s = 14.6810,
            Customer_Location__Longitude__s = 77.6000
        );
        insert customer;

        Dealer__c dealer = new Dealer__c(
            Name = 'Test Dealer',
            Dealer_Location__Latitude__s = 14.6819,
            Dealer_Location__Longitude__s = 77.6006
        );
        insert dealer;

        customer = [
            SELECT Id,
                   Customer_Location__Latitude__s,
                   Customer_Location__Longitude__s
            FROM Account
            WHERE Id = :customer.Id
        ];

        Test.startTest();

        Id result =
            NearestDealerAssignment.findNearestDealer(customer);

        Test.stopTest();

        System.assertEquals(
            dealer.Id,
            result,
            'The nearest dealer should be returned.'
        );
    }
}