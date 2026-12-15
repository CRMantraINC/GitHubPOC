import { LightningElement } from 'lwc';
import getAllAccounts from '@salesforce/apex/AccountFetchController.getAllAccounts';    

export default class DeploymentDemo extends LightningElement {

    userName = '';
    message = 'Welcome to Salesforce!';

    handleNameChange(event) {
        this.userName = event.target.value;
    }

    handleClick() {
        const name = this.userName.trim();

        this.message = name
            ? `Welcome, ${name}!`
            : 'Welcome to Salesforce!';
    }
}