public with sharing class MemberDependencyMongoSync {
    
    @AuraEnabled
    public static void syncMemberDependencies() {
        // ------------------------------
        // 1️⃣ Query all active Member Dependencies where both parent and dependent are active
        // ------------------------------
        List<MemberDependency__c> dependencies = [
            SELECT Id, Name, DependencyType__c, CallOrder__c, Condition__c,
            ParentMember__c, DependantMember__c,
            ParentMember__r.Id, ParentMember__r.Name, ParentMember__r.EntityType__c,
            ParentMember__r.Description__c, ParentMember__r.Intent__c, ParentMember__r.Status__c,
            ParentMember__r.InputSchema__c, ParentMember__r.OutputSchema__c, ParentMember__r.Version__c,
            ParentMember__r.ExecutionEndpoint__c,
            DependantMember__r.Id, DependantMember__r.Name, DependantMember__r.EntityType__c,
            DependantMember__r.Description__c, DependantMember__r.Intent__c, DependantMember__r.Status__c,
            DependantMember__r.InputSchema__c, DependantMember__r.OutputSchema__c, DependantMember__r.Version__c,
            DependantMember__r.ExecutionEndpoint__c
            FROM MemberDependency__c
            WHERE ParentMember__r.Status__c = 'Active'
            AND DependantMember__r.Status__c = 'Active'
            ORDER BY ParentMember__r.Name, DependantMember__r.Name
        ];
        
        if(dependencies.isEmpty()) return;
        
        // ------------------------------
        // 2️⃣ Group dependencies by parent member
        // ------------------------------
        Map<Id, Map<String,Object>> parentMap = new Map<Id, Map<String,Object>>();
        System.debug('Total dependencies found: ' + dependencies.size());
        for (MemberDependency__c dep : dependencies) {
            
            Id parentId = dep.ParentMember__c;
            
            // Initialize parent entry once per parent
            if (!parentMap.containsKey(parentId)) {
                
                Map<String,Object> parentMember = new Map<String,Object>{
                    'parentMemberId'      => dep.ParentMember__r.Id,
                        'name'                => dep.ParentMember__r.Name,
                        'entityType'          => dep.ParentMember__r.EntityType__c,
                        'description'         => dep.ParentMember__r.Description__c,
                        'intent'              => dep.ParentMember__r.Intent__c,
                        'status'              => dep.ParentMember__r.Status__c,
                        'inputSchema'         => dep.ParentMember__r.InputSchema__c,
                        'outputSchema'        => dep.ParentMember__r.OutputSchema__c,
                        'version'             => dep.ParentMember__r.Version__c,
                        'executionEndpoint'   => dep.ParentMember__r.ExecutionEndpoint__c
                        };
                            
                            parentMap.put(parentId, new Map<String,Object>{
                                'parentMember'     => parentMember,
                                    'dependentMembers' => new List<Map<String,Object>>()
                                    });
            }
            
            // Build dependent member entry (one per dependency)
            Map<String,Object> dependentMember = new Map<String,Object>{
                'memberDependencyId' => dep.Id,
                    'memberId'           => dep.DependantMember__r.Id,
                    'name'               => dep.DependantMember__r.Name,
                    'entityType'         => dep.DependantMember__r.EntityType__c,
                    'description'        => dep.DependantMember__r.Description__c,
                    'intent'             => dep.DependantMember__r.Intent__c,
                    'status'             => dep.DependantMember__r.Status__c,
                    'inputSchema'        => dep.DependantMember__r.InputSchema__c,
                    'outputSchema'       => dep.DependantMember__r.OutputSchema__c,
                    'version'            => dep.DependantMember__r.Version__c,
                    'executionEndpoint'  => dep.DependantMember__r.ExecutionEndpoint__c,
                    'dependencyType'     => dep.DependencyType__c,
                    'callOrder'          => dep.CallOrder__c,
                    'condition'          => dep.Condition__c
                    };
                        
                        // Add dependent to its parent
                        ((List<Map<String,Object>>) parentMap.get(parentId).get('dependentMembers'))
                        .add(dependentMember);
        }
        
        // ------------------------------
        // 3️⃣ Convert map to list for payload
        // ------------------------------
        List<Map<String,Object>> payload = new List<Map<String,Object>>();
        payload.addAll(parentMap.values());
        
        System.debug('Final Payload to sync to Mongo: ' + JSON.serializePretty(payload));
        
        // ------------------------------
        // 4️⃣ Enqueue Queueable for Mongo callout
        // ------------------------------
        System.enqueueJob(new MemberDependencyMongoSyncQueueable(payload));
    }
}