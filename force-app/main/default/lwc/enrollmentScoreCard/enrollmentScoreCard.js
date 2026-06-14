import { LightningElement, api, wire } from 'lwc';
import getLatestScore from '@salesforce/apex/EnrollmentScoreCardController.getLatestScore';

export default class EnrollmentScoreCard extends LightningElement {
    @api recordId;

    @wire(getLatestScore, { contactId: '$recordId' })
    score;

    get badgeClass() {
        const priority = this.score?.data?.priority;
        return `priority-badge ${priority ? priority.toLowerCase() : ''}`;
    }

    get scoreClass() {
        const priority = this.score?.data?.priority;
        return `score-value ${priority ? priority.toLowerCase() : ''}`;
    }
}
