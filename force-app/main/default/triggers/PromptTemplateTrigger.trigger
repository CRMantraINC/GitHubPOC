trigger PromptTemplateTrigger on PromptTemplate__c (
    before insert,
    before update,
    before delete,
    after update
) {

    // ------------------------------
    // BEFORE INSERT / UPDATE / DELETE: Validations
    // ------------------------------
    if (Trigger.isBefore) {
        PromptTemplateHandler.validateBeforeSave(Trigger.new, Trigger.oldMap, Trigger.isInsert, Trigger.isDelete);
    }

    // ------------------------------
    // AFTER UPDATE: Handle Status change Active → Draft/Retired
    // ------------------------------
    if (Trigger.isAfter && Trigger.isUpdate) {
        PromptTemplateHandler.handleActiveToInactiveStatus(Trigger.new, Trigger.oldMap);
    }
}