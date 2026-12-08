import { LightningElement } from 'lwc';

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