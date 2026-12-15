public class PromptConfigHandler {

    private static Boolean isUpdatingJSON = false;

    /* =========================================================
     * VALIDATION:
     * - Parent version must be Draft
     * - RecordType DeveloperName must match
     * ========================================================= */
    public static void validateDraftAndRecordType(
        List<PromptConfig__c> configs
    ) {

        Set<Id> versionIds = new Set<Id>();

        for (PromptConfig__c cfg : configs) {
            if (cfg.PromptTemplateVersion__c != null) {
                versionIds.add(cfg.PromptTemplateVersion__c);
            }
        }

        if (versionIds.isEmpty()) return;

        /* Query parent versions with RecordType name */
        Map<Id, PromptTemplateVersion__c> versionMap =
            new Map<Id, PromptTemplateVersion__c>(
                [
                    SELECT Id,
                           Status__c,
                           RecordType.DeveloperName
                    FROM PromptTemplateVersion__c
                    WHERE Id IN :versionIds
                ]
            );

        /* Query RecordType names for PromptConfig */
        Map<Id, String> configRTMap = new Map<Id, String>();
        for (RecordType rt : [
            SELECT Id, DeveloperName
            FROM RecordType
            WHERE SObjectType = 'PromptConfig__c'
        ]) {
            configRTMap.put(rt.Id, rt.DeveloperName);
        }

        for (PromptConfig__c cfg : configs) {

            PromptTemplateVersion__c version =
                versionMap.get(cfg.PromptTemplateVersion__c);

            if (version == null) continue;

            String configRTName = configRTMap.get(cfg.RecordTypeId);
            String versionRTName = version.RecordType.DeveloperName;

            /* RecordType NAME enforcement */
            if (configRTName != versionRTName) {
                cfg.addError(
                    'Tenplate Config type and Template Version type must match. ' +
                    'Please select a ' + configRTName + ' Template version.'
                );
                continue;
            }

            /* Draft-only enforcement */
            if (version.Status__c != 'Draft') {
                cfg.addError(
                    'Template Config can be created or modified only when ' +
                    'the Template Version is in Draft status.'
                );
            }
        }
    }

    /* =========================================================
     * JSON rebuild (RecordType-safe)
     * ========================================================= */
    public static void updatePromptJSON(Set<Id> versionIds) {

        if (isUpdatingJSON) return;
        isUpdatingJSON = true;

        /* Query versions with RecordType name */
        Map<Id, PromptTemplateVersion__c> versionMap =
            new Map<Id, PromptTemplateVersion__c>(
                [
                    SELECT Id,
                           RecordType.DeveloperName
                    FROM PromptTemplateVersion__c
                    WHERE Id IN :versionIds
                ]
            );

        /* Query RecordType names for PromptConfig */
        Map<Id, String> configRTMap = new Map<Id, String>();
        for (RecordType rt : [
            SELECT Id, DeveloperName
            FROM RecordType
            WHERE SObjectType = 'PromptConfig__c'
        ]) {
            configRTMap.put(rt.Id, rt.DeveloperName);
        }

        List<PromptConfig__c> allConfigs = [
            SELECT Id,
                   Name,
                   PromptTemplateVersion__c,
                   RecordTypeId,
                   ConfigType__c,
                   PlaceholderName__c,
                   DataType__c,
                   IsRequired__c,
                   DefaultValue__c,
                   Description__c,
                   ToolName__c,
                   SourceType__c
            FROM PromptConfig__c
            WHERE PromptTemplateVersion__c IN :versionIds
        ];

        Map<Id, List<Map<String, Object>>> versionToConfigs =
            new Map<Id, List<Map<String, Object>>>();

        for (PromptConfig__c cfg : allConfigs) {

            PromptTemplateVersion__c version =
                versionMap.get(cfg.PromptTemplateVersion__c);

            if (version == null) continue;

            /* Defensive RecordType NAME check */
            if (configRTMap.get(cfg.RecordTypeId)
                != version.RecordType.DeveloperName) {
                continue;
            }

            if (!versionToConfigs.containsKey(cfg.PromptTemplateVersion__c)) {
                versionToConfigs.put(
                    cfg.PromptTemplateVersion__c,
                    new List<Map<String, Object>>()
                );
            }

            versionToConfigs.get(cfg.PromptTemplateVersion__c).add(
                new Map<String, Object>{
                    'Id' => cfg.Id,
                    'Name' => cfg.Name,
                    'ConfigType' => cfg.ConfigType__c,
                    'PlaceholderName' => cfg.PlaceholderName__c,
                    'DataType' => cfg.DataType__c,
                    'IsRequired' => cfg.IsRequired__c,
                    'DefaultValue' => cfg.DefaultValue__c,
                    'Description' => cfg.Description__c,
                    'ToolName' => cfg.ToolName__c,
                    'SourceType' => cfg.SourceType__c
                }
            );
        }

        List<PromptTemplateVersion__c> versionsToUpdate =
            new List<PromptTemplateVersion__c>();

        for (Id versionId : versionIds) {
            List<Map<String, Object>> cfgs =
                versionToConfigs.containsKey(versionId)
                ? versionToConfigs.get(versionId)
                : new List<Map<String, Object>>();

            versionsToUpdate.add(
                new PromptTemplateVersion__c(
                    Id = versionId,
                    PromptJSON__c = JSON.serialize(cfgs)
                )
            );
        }

        if (!versionsToUpdate.isEmpty()) {
            update versionsToUpdate;
        }

        isUpdatingJSON = false;
    }
}