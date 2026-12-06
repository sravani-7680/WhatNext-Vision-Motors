import { LightningElement, api, wire } from 'lwc';
import getDealerDistances from '@salesforce/apex/DealerDistanceService.getDealerDistances';

const COLUMNS = [
    { label: 'Dealer Name', fieldName: 'dealerName', type: 'text' },
    { label: 'City', fieldName: 'city', type: 'text' },
    { label: 'Address', fieldName: 'address', type: 'text' },
    { label: 'Distance (km)', fieldName: 'distanceInKm', type: 'number', typeAttributes: { maximumFractionDigits: 2 } }
];

export default class NearestDealersList extends LightningElement {
    @api recordId;
    columns = COLUMNS;
    dealers = [];
    error;

    @wire(getDealerDistances, { customerId: '$recordId' })
    wiredDealers({ error, data }) {
        if (data) {
            this.dealers = data;
            this.error = undefined;
        } else if (error) {
            this.error = error;
            this.dealers = [];
        }
    }

    get hasDealers() {
        return this.dealers && this.dealers.length > 0;
    }
}
