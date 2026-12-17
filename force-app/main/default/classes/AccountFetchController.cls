public with sharing class AccountFetchController {

    @AuraEnabled(cacheable=true)
    public static List<Account> getAllAccounts() {
        system.debug('ps inside AccountFetchController');
        return [
            SELECT Id, Name,test1__c,test7__c
            FROM Account
            WITH USER_MODE
            ORDER BY Name
        ];
    }
}