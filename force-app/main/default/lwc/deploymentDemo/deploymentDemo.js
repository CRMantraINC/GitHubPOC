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

    connectedCallback() {
        this.fetchAccounts();
    }

    fetchAccountsgit branch --show-current() {
        getAllAccounts()
            .then(result => {
                this.accounts = result;
                this.error = undefined;

                console.log('Accounts:', JSON.stringify(result));
            })
            .catch(error => {
                this.error = error;
                console.error('Error fetching accounts:', error);
            });
    }
}