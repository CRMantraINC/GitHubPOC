trigger PromptConfigTrigger on PromptConfig__c (
    before insert,
    before update,
    after insert,
    after update,
    after delete,
    after undelete
) {

    /* --------------------------------------------
     * BEFORE: validations
     * -------------------------------------------- */
    if (Trigger.isBefore && (Trigger.isInsert || Trigger.isUpdate)) {
        PromptConfigHandler.validateDraftAndRecordType(
            Trigger.new
        );
    }

    /* --------------------------------------------
     * Collect affected versions
     * -------------------------------------------- */
    Set<Id> versionIds = new Set<Id>();

    if (Trigger.isInsert || Trigger.isUpdate || Trigger.isUndelete) {
        for (PromptConfig__c c : Trigger.new) {
            if (c.PromptTemplateVersion__c != null) {
                versionIds.add(c.PromptTemplateVersion__c);
            }
        }
    }

    if (Trigger.isDelete) {
        for (PromptConfig__c c : Trigger.old) {
            if (c.PromptTemplateVersion__c != null) {
                versionIds.add(c.PromptTemplateVersion__c);
            }
        }
    }

    /* --------------------------------------------
     * AFTER: rebuild JSON
     * -------------------------------------------- */
    if (!versionIds.isEmpty() &&
        (Trigger.isAfter || Trigger.isUndelete)) {
        PromptConfigHandler.updatePromptJSON(versionIds);
    }
}