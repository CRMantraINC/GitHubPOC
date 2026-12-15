public class PromptTemplateHandler {

    /**
     * Validation before insert/update/delete
     */
    public static void validateBeforeSave(
        List<PromptTemplate__c> newList,
        Map<Id, PromptTemplate__c> oldMap,
        Boolean isInsert,
        Boolean isDelete
    ) {
        Boolean isSysAdmin = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name == 'System Administrator';

        // Before insert/update
        if (!isDelete && newList != null) {
            for (PromptTemplate__c newRec : newList) {
                PromptTemplate__c oldRec = (oldMap != null && oldMap.containsKey(newRec.Id)) ? oldMap.get(newRec.Id) : null;

                // Only System Admin
                if (!isSysAdmin) {
                    newRec.addError('Only System Administrators can perform this operation on Prompt Templates.');
                    continue;
                }

                // Prevent editing fields of active templates (except Status)
                if (oldRec != null && oldRec.Status__c == 'Active') {
                    Map<String, Object> oldFields = oldRec.getPopulatedFieldsAsMap();
                    Map<String, Object> newFields = newRec.getPopulatedFieldsAsMap();
                    Boolean otherFieldChanged = false;

                    for (String fieldName : newFields.keySet()) {
                        if (fieldName == 'Status__c') continue;
                        Object oldVal = oldFields.containsKey(fieldName) ? oldFields.get(fieldName) : null;
                        Object newVal = newFields.get(fieldName);
                        if ((oldVal == null && newVal != null) || (oldVal != null && !oldVal.equals(newVal))) {
                            otherFieldChanged = true;
                            break;
                        }
                    }

                    if (otherFieldChanged) {
                        newRec.addError('Active Prompt Templates can only have Status updated. Other fields cannot be changed.');
                    }
                }
            }
        }

        // Before delete
        if (isDelete && oldMap != null) {
            for (PromptTemplate__c oldRecDel : oldMap.values()) {
                if (oldRecDel != null && oldRecDel.Status__c == 'Active') {
                    oldRecDel.addError('Active Prompt Templates cannot be deleted. Change status to Draft/Retired first.');
                }
            }
        }
    }

    /**
     * Handles status change from Active → Draft/Retired
     * Only runs for insert/update, NOT delete
     */
    public static void handleActiveToInactiveStatus(
        List<PromptTemplate__c> newList,
        Map<Id, PromptTemplate__c> oldMap
    ) {
        if (newList == null || oldMap == null || oldMap.isEmpty()) return;

        Set<Id> templatesToUpdateVersions = new Set<Id>();

        for (PromptTemplate__c newRec : newList) {
            if (!oldMap.containsKey(newRec.Id)) continue;
            PromptTemplate__c oldRec = oldMap.get(newRec.Id);
            if (oldRec == null) continue;

            // Status changed from Active → Draft/Retired
            if (oldRec.Status__c == 'Active' && newRec.Status__c != 'Active') {
                templatesToUpdateVersions.add(newRec.Id);
            }
        }

        if (!templatesToUpdateVersions.isEmpty()) {
            List<PromptTemplateVersion__c> versionsToDraft = [
                SELECT Id, Status__c
                FROM PromptTemplateVersion__c
                WHERE PromptTemplate__c IN :templatesToUpdateVersions
                  AND Status__c = 'Active'
            ];

            for (PromptTemplateVersion__c v : versionsToDraft) {
                v.Status__c = 'Draft';
            }

            if (!versionsToDraft.isEmpty()) {
                update versionsToDraft;
            }
        }
    }
}