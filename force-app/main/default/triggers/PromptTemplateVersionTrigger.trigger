trigger PromptTemplateVersionTrigger on PromptTemplateVersion__c (
    after insert,
    after update,
    before update,
    before insert,
    before delete
) {

    // ------------------------------
    // BEFORE INSERT / UPDATE: Validations
    // ------------------------------
    if (Trigger.isBefore && (Trigger.isInsert || Trigger.isUpdate)) {
        PromptTemplateVersionHandler.validateBeforeSave(Trigger.new, Trigger.oldMap);
    }

    // ------------------------------
    // AFTER INSERT / UPDATE: Mongo sync and single active enforcement
    // ------------------------------
    if (Trigger.isAfter && (Trigger.isInsert || Trigger.isUpdate)) {

        Set<Id> activateIds = new Set<Id>();
        Set<Id> deactivateIds = new Set<Id>();

        for (Integer i = 0; i < Trigger.new.size(); i++) {
            PromptTemplateVersion__c newV = Trigger.new[i];
            PromptTemplateVersion__c oldV = Trigger.isUpdate ? Trigger.old[i] : null;

            // 1️⃣ Activate: newly created or updated to Active
            if (newV.Status__c == 'Active' &&
                (Trigger.isInsert || (oldV != null && oldV.Status__c != 'Active'))) {
                activateIds.add(newV.Id);
            }

            // 2️⃣ Deactivate: Active → Draft/Retired
            if (Trigger.isUpdate && oldV != null && oldV.Status__c == 'Active' && newV.Status__c != 'Active') {
                deactivateIds.add(newV.Id);
            }
        }

        if (!activateIds.isEmpty() || !deactivateIds.isEmpty()) {
            System.enqueueJob(new PromptVersionMongoSyncQueueable(activateIds, deactivateIds));
        }
    }

    // ------------------------------
    // BEFORE DELETE: Prevent deletion rules
    // ------------------------------
    if (Trigger.isBefore && Trigger.isDelete) {
        PromptTemplateVersionHandler.preventDeletion(Trigger.old);
    }
}