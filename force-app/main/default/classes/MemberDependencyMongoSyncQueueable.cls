public class MemberDependencyMongoSyncQueueable implements Queueable, Database.AllowsCallouts {
    private List<Map<String,Object>> payload;

    public MemberDependencyMongoSyncQueueable(List<Map<String,Object>> payload) {
        this.payload = payload;
    }

    public void execute(QueueableContext context) {
    if(payload == null || payload.isEmpty()) return;

    // Ensure root-level parentMemberId exists for Mongo UPSERT
   /* for (Map<String,Object> p : payload) {
        Map<String,Object> parentFields = (Map<String,Object>)p.get('parentMember');
        if(parentFields != null && parentFields.containsKey('Id')) {
            p.put('parentMemberId', parentFields.get('Id'));
        }
    }*/
     System.debug('Final Payload to sync to Mongo 2: ' + JSON.serializePretty(payload));
    try {
        HttpRequest req = new HttpRequest();
        req.setEndpoint('callout:MiddlewareAPI/sync_member_dependencies'); // Named Credential
        req.setMethod('POST');
        req.setHeader('Content-Type', 'application/json');
        req.setBody(JSON.serialize(payload));

        Http http = new Http();
        HttpResponse res = http.send(req);

        if (res.getStatusCode() >= 200 && res.getStatusCode() < 300) {
            System.debug('Member dependencies sync successful');
        } else {
            System.debug('Member dependencies sync failed: ' + res.getBody());
        }
    } catch(Exception e) {
        System.debug('Callout error: ' + e.getMessage());
    }
}
}