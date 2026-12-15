public with sharing class AccountFetchController {

    @AuraEnabled(cacheable=true)
    public static List<Account> getAllAccounts() {
        return [
            SELECT Id, Name,test__c
            FROM Account
            WITH USER_MODE
            ORDER BY Name
        ];
    }
}