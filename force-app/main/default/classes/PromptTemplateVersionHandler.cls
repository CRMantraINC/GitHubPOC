public class PromptTemplateVersionHandler {

    /**
     * Prevent deletion of active versions and non-admin users
     */
    public static void preventDeletion(List<PromptTemplateVersion__c> oldVersions) {

        Boolean isSysAdmin = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name == 'System Administrator';

        for (PromptTemplateVersion__c v : oldVersions) {
            if (!isSysAdmin) {
                v.addError('Only System Administrators can delete Prompt Template Versions.');
                continue;
            }

            if (v.Status__c == 'Active') {
                v.addError('Active versions cannot be deleted. Please retire or draft it first.');
            }
        }
    }

    /**
     * Validate before insert or update
     */
    public static void validateBeforeSave(List<PromptTemplateVersion__c> newList, Map<Id, PromptTemplateVersion__c> oldMap) {

        Boolean isSysAdmin = [SELECT Name FROM Profile WHERE Id = :UserInfo.getProfileId()].Name == 'System Administrator';

        // Bulk query parent templates with record type and status
        Set<Id> parentIds = new Set<Id>();
        for (PromptTemplateVersion__c v : newList) {
            if (v.PromptTemplate__c != null) parentIds.add(v.PromptTemplate__c);
        }

        Map<Id, PromptTemplate__c> parentTemplates = new Map<Id, PromptTemplate__c>(
            [SELECT Id, Status__c, RecordType.DeveloperName FROM PromptTemplate__c WHERE Id IN :parentIds]
        );

        for (PromptTemplateVersion__c newV : newList) {

            PromptTemplateVersion__c oldV = (oldMap != null && oldMap.containsKey(newV.Id)) ? oldMap.get(newV.Id) : null;

            // 1️⃣ Only SysAdmin can insert/update
            if (!isSysAdmin) {
                newV.addError('Only System Administrators can create or update Prompt Template Versions.');
                continue;
            }

            // 2️⃣ Prevent updating any field for Active versions except Status
            if (oldV != null && oldV.Status__c == 'Active') {
                Map<String, Object> oldFields = oldV.getPopulatedFieldsAsMap();
                Map<String, Object> newFields = newV.getPopulatedFieldsAsMap();

                Boolean otherFieldChanged = false;
                for (String fieldName : newFields.keySet()) {
                    if (fieldName == 'Status__c') continue; // Status is allowed
                    Object oldVal = oldFields.containsKey(fieldName) ? oldFields.get(fieldName) : null;
                    Object newVal = newFields.get(fieldName);
                    if ((oldVal == null && newVal != null) || (oldVal != null && !oldVal.equals(newVal))) {
                        otherFieldChanged = true;
                        break;
                    }
                }

                if (otherFieldChanged) {
                    newV.addError('Active versions can only have their Status updated. Other fields cannot be changed.');
                    continue;
                }
            }

            // 3️⃣ Only allow creating/updating to Active if parent PromptTemplate is Active
            if (newV.Status__c == 'Active') {
                PromptTemplate__c parentTemplate = parentTemplates.get(newV.PromptTemplate__c);
                if (parentTemplate == null || parentTemplate.Status__c != 'Active') {
                    newV.addError('Cannot create or activate a version if the parent Prompt Template is not Active.');
                }
            }

            // 4️⃣ Enforce Record Type match: version type = template type
            PromptTemplate__c parentTemplate = parentTemplates.get(newV.PromptTemplate__c);
            if (parentTemplate != null && newV.RecordTypeId != null) {
                RecordType versionRT = [SELECT DeveloperName FROM RecordType WHERE Id = :newV.RecordTypeId LIMIT 1];
                if (versionRT.DeveloperName != parentTemplate.RecordType.DeveloperName) {
                    newV.addError(
                        'Record Type mismatch: PromptTemplateVersion type (' +
                        versionRT.DeveloperName +
                        ') must match parent PromptTemplate type (' +
                        parentTemplate.RecordType.DeveloperName +
                        ').'
                    );
                }
            }
        }
    }
}