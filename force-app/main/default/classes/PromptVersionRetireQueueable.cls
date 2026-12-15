public class PromptVersionRetireQueueable implements Queueable {

    private Set<Id> activateIds;

    public PromptVersionRetireQueueable(Set<Id> activateIds) {
        this.activateIds = activateIds;
    }

    public void execute(QueueableContext context) {
        if (activateIds == null || activateIds.isEmpty()) return;

        // Map version → template
        Map<Id, Id> versionToTemplate = new Map<Id, Id>();
        for (PromptTemplateVersion__c v : [
            SELECT Id, PromptTemplate__c 
            FROM PromptTemplateVersion__c 
            WHERE Id IN :activateIds
        ]) {
            versionToTemplate.put(v.Id, v.PromptTemplate__c);
        }

        Set<Id> templatesToCheck = new Set<Id>(versionToTemplate.values());

        // Find other active versions for the same templates
        List<PromptTemplateVersion__c> otherActiveVersions = [
            SELECT Id, Status__c 
            FROM PromptTemplateVersion__c
            WHERE PromptTemplate__c IN :templatesToCheck
              AND Status__c = 'Active'
              AND Id NOT IN :activateIds
        ];

        Set<Id> retiredIds = new Set<Id>();
        if (!otherActiveVersions.isEmpty()) {
            for (PromptTemplateVersion__c v : otherActiveVersions) {
                v.Status__c = 'Retired';
                retiredIds.add(v.Id);
            }
            update otherActiveVersions;
        }

        // ------------------------------
        // Enqueue the callout job (Mongo sync)
        // ------------------------------
        System.enqueueJob(
            new PromptVersionMongoSyncQueueable(activateIds, retiredIds)
        );
    }
}