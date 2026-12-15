public with sharing class MiddlewareSyncJob implements Queueable, Database.AllowsCallouts {
    private List<Id> templateIds;

    public MiddlewareSyncJob(List<Id> templateIds){
        this.templateIds = templateIds;
    }

    public void execute(QueueableContext ctx){
        if(templateIds.isEmpty()) return;

        List<PromptTemplate__c> templates = [
            SELECT Id, Name, Description__c, DeploymentEnvironment__c, Status__c, Intent__c, OwnerId, CreatedById, LastModifiedById, Tags__c, ConsumerType__c, ConsumerName__c, Priority__c
            FROM PromptTemplate__c
            WHERE Id IN :templateIds
        ];

        for(PromptTemplate__c t : templates){
            // pick last active version
            PromptTemplateVersion__c lastActive = getLastActiveVersion(t.Id);

            List<PromptConfig__c> configs = lastActive != null ?
                [SELECT Id, PlaceholderName__c, DataType__c, IsRequired__c, DefaultValue__c, Description__c, ToolName__c, SourceType__c
                 FROM PromptConfig__c WHERE PromptTemplateVersion__c = :lastActive.Id] : new List<PromptConfig__c>();

            Map<String,Object> templateMap = new Map<String,Object>{
                'Id' => t.Id,
                'Name' => t.Name,
                'Description__c' => t.Description__c,
                'DeploymentEnvironment__c' => t.DeploymentEnvironment__c,
                'Status__c' => t.Status__c,
                'Intent__c' => t.Intent__c,
                'OwnerId' => t.OwnerId,
                'CreatedById' => t.CreatedById,
                'LastModifiedById' => t.LastModifiedById,
                'Tags__c' => t.Tags__c,
                'ConsumerType__c' => t.ConsumerType__c,
                'ConsumerName__c' => t.ConsumerName__c,
                'Priority__c' => t.Priority__c,
                'activeVersion' => lastActive != null ? new Map<String,Object>{
                    'Id' => lastActive.Id,
                    'Name' => lastActive.Name,
                    'TemplateText__c' => lastActive.TemplateText__c
                } : null,
                'configs' => configs
            };

            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:MiddlewareAPI/sync_prompt_template');
            req.setMethod('POST');
            req.setHeader('Content-Type','application/json');
            req.setBody(JSON.serialize(new Map<String,Object>{'template'=>templateMap}));

            Http http = new Http();
            try {
                HttpResponse res = http.send(req);
                System.debug('Middleware response: ' + res.getBody());
            } catch(Exception ex){
                System.debug('Callout failed: ' + ex.getMessage());
            }
        }
    }

    private PromptTemplateVersion__c getLastActiveVersion(Id templateId){
        Date today = Date.today();
        List<PromptTemplateVersion__c> versions = [
            SELECT Id, Name, VersionNumber__c, TemplateText__c, Status__c
            FROM PromptTemplateVersion__c
            WHERE PromptTemplate__c = :templateId
            ORDER BY VersionNumber__c DESC NULLS LAST
            LIMIT 10
        ];
        for(PromptTemplateVersion__c v : versions){
            if(v.Status__c == 'Active') return v;
        }
        return versions.isEmpty() ? null : versions[0];
    }
}