public with sharing class PromptVersionMongoSync implements Database.AllowsCallouts {

    public static void syncPromptVersions(Set<Id> versionIds) {

        if (versionIds == null || versionIds.isEmpty()) return;

        // 1. Query active versions with template & record type info
        List<PromptTemplateVersion__c> versions = [
            SELECT Id,
                   Name,
                   VersionNumber__c,
                   TemplateText__c,
                   Status__c,
                   ExpectedOutput__c,
                   EffectiveStartDate__c,
                   EffectiveEndDate__c,
                   LLMProvider__c,
                   LlmModel__c,
                   OutputFormat__c,
                   PromptJSON__c,
                   LastModifiedDate,
                   RecordType.DeveloperName,
                   
                   PromptTemplate__r.Id,
                   PromptTemplate__r.Name,
                   PromptTemplate__r.Description__c,
                   PromptTemplate__r.DeploymentEnvironment__c,
                   PromptTemplate__r.Status__c,
                   PromptTemplate__r.Intent__c,
                   PromptTemplate__r.Tags__c,
                   PromptTemplate__r.ConsumerType__c,
                   PromptTemplate__r.ConsumerName__c,
                   PromptTemplate__r.ConsumerSubUnitName__c,
                   PromptTemplate__r.Priority__c
            FROM PromptTemplateVersion__c
            WHERE Id IN :versionIds
        ];

        // 2. Group by domain (Prompt vs Validation)
        Map<String, List<Map<String, Object>>> domainPayload = new Map<String, List<Map<String, Object>>>();

        for (PromptTemplateVersion__c v : versions) {
            if (v.Status__c != 'Active') continue; // only active versions

            String domain = v.RecordType.DeveloperName; // e.g., "Prompt" or "Validation" or "Test Case"

            if (!domainPayload.containsKey(domain)) {
                domainPayload.put(domain, new List<Map<String, Object>>());
            }

            Map<String, Object> doc = new Map<String, Object>{
                'promptVersionId' => v.Id,
                'domainType'      => domain,
                'versionName'     => v.Name,
                'versionNumber'   => v.VersionNumber__c,
                'status'          => v.Status__c,
                'expectedOutput'  => v.ExpectedOutput__c,
                'effective'       => new Map<String,Object>{
                    'start' => v.EffectiveStartDate__c,
                    'end'   => v.EffectiveEndDate__c
                },
                'llm' => new Map<String,Object>{
                    'provider'     => v.LLMProvider__c,
                    'model'        => v.LlmModel__c,
                    'outputFormat' => v.OutputFormat__c
                },
                'promptText'   => v.TemplateText__c,
                'promptConfig' =>
                    v.PromptJSON__c != null
                    ? JSON.deserializeUntyped(v.PromptJSON__c)
                    : new List<Object>(),
                'template' => new Map<String,Object>{
                    'templateId'            => v.PromptTemplate__r.Id,
                    'name'                  => v.PromptTemplate__r.Name,
                    'description'           => v.PromptTemplate__r.Description__c,
                    'intent'                => v.PromptTemplate__r.Intent__c,
                    'tags'                  => v.PromptTemplate__r.Tags__c,
                    'consumerType'          => v.PromptTemplate__r.ConsumerType__c,
                    'consumerName'          => v.PromptTemplate__r.ConsumerName__c,
                    'consumerSubUnit'       => v.PromptTemplate__r.ConsumerSubUnitName__c,
                    'priority'              => v.PromptTemplate__r.Priority__c,
                    'deploymentEnvironment' => v.PromptTemplate__r.DeploymentEnvironment__c,
                    'status'                => v.PromptTemplate__r.Status__c
                },
                'lastUpdated' => v.LastModifiedDate
            };

            domainPayload.get(domain).add(doc);
        }

        // 3. Call Mongo for each domain
        for (String domain : domainPayload.keySet()) {
            callMongoUpsert(domain, domainPayload.get(domain));
        }
    }

    public static void deletePromptVersions(Set<Id> versionIds) {
        if (versionIds == null || versionIds.isEmpty()) return;

        List<PromptTemplateVersion__c> versions = [
            SELECT Id, RecordType.DeveloperName
            FROM PromptTemplateVersion__c
            WHERE Id IN :versionIds
        ];

        Map<String, List<Map<String,Object>>> payloadByDomain = new Map<String, List<Map<String,Object>>>();

        for (PromptTemplateVersion__c v : versions) {
            String domain = v.RecordType.DeveloperName;
            if (!payloadByDomain.containsKey(domain)) {
                payloadByDomain.put(domain, new List<Map<String,Object>>());
            }
            payloadByDomain.get(domain).add(new Map<String,Object>{'promptVersionId' => v.Id});
        }

        for (String domain : payloadByDomain.keySet()) {
            callMongoDelete(domain, payloadByDomain.get(domain));
        }
    }

    /* =====================================================
       Helper: UPSERT call to Mongo via Named Credential
       ===================================================== */
    private static void callMongoUpsert(String domain, List<Map<String,Object>> payload) {
        if (payload.isEmpty()) return;

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:MiddlewareAPI/sync_prompt_versions?domain=' + domain);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        try {
            HttpResponse res = http.send(req);
            if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
                System.debug('Mongo UPSERT successful for domain ' + domain);
            } else {
                System.debug('Mongo UPSERT failed: ' + res.getBody());
                // optional: add retry logic or Queueable
            }
        } catch (CalloutException e) {
            System.debug('Mongo UPSERT callout error: ' + e.getMessage());
        }
    }

    /* =====================================================
       Helper: DELETE call to Mongo via Named Credential
       ===================================================== */
    private static void callMongoDelete(String domain, List<Map<String,Object>> payload) {
        if (payload.isEmpty()) return;

        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:MiddlewareAPI/delete_prompt_versions?domain=' + domain);
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        try {
            HttpResponse res = http.send(req);
            if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
                System.debug('Mongo DELETE successful for domain ' + domain);
            } else {
                System.debug('Mongo DELETE failed: ' + res.getBody());
            }
        } catch (CalloutException e) {
            System.debug('Mongo DELETE callout error: ' + e.getMessage());
        }
    }
}