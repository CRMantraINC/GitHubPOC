public class PromptVersionMongoSyncQueueable implements Queueable, Database.AllowsCallouts {

    private Set<Id> activateIds;
    private Set<Id> deactivateIds;

    public PromptVersionMongoSyncQueueable(Set<Id> activateIds, Set<Id> deactivateIds) {
        this.activateIds = activateIds != null ? activateIds : new Set<Id>();
        this.deactivateIds = deactivateIds != null ? deactivateIds : new Set<Id>();
    }

    public void execute(QueueableContext context) {
    // 1. Query necessary data
    Map<Id, PromptTemplateVersion__c> versionMap = new Map<Id, PromptTemplateVersion__c>(
        [SELECT Id, PromptTemplate__c, RecordType.DeveloperName 
         FROM PromptTemplateVersion__c WHERE Id IN :activateIds]
    );

    List<PromptTemplateVersion__c> toRetire = new List<PromptTemplateVersion__c>();
    
    // 2. Identify records to retire, but DO NOT update them yet
    for (PromptTemplateVersion__c v : versionMap.values()) {
        if (v.RecordType.DeveloperName == 'Prompt') {
            List<PromptTemplateVersion__c> otherActive = [
                SELECT Id FROM PromptTemplateVersion__c
                WHERE PromptTemplate__c = :v.PromptTemplate__c
                AND Status__c = 'Active' AND Id != :v.Id
            ];

            for (PromptTemplateVersion__c other : otherActive) {
                // Add to our list for later DML
                toRetire.add(new PromptTemplateVersion__c(Id = other.Id, Status__c = 'Retired'));
                // Add to deactivation list for Mongo sync
                deactivateIds.add(other.Id);
            }
        }
    }

    // 3. PERFORM CALLOUTS FIRST 
    // (No DML has happened in this transaction yet, so this is allowed)
    if (!activateIds.isEmpty()) {
        PromptVersionMongoSync.syncPromptVersions(activateIds);
    }

    if (!deactivateIds.isEmpty()) {
        PromptVersionMongoSync.deletePromptVersions(deactivateIds);
    }

    // 4. PERFORM DML LAST
    // Once the callouts are done, it's safe to update the database
    if (!toRetire.isEmpty()) {
        update toRetire;
    }
}
}