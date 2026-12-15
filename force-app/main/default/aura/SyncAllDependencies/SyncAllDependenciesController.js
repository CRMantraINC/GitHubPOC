({
    handleClick : function(component, event, helper) {
        var action = component.get("c.syncMemberDependencies");
        
        action.setCallback(this, function(response) {
            var state = response.getState();
            if (state === "SUCCESS") {
                alert('Member dependencies synced to the runtime server successfully!');
                
                // Close the quick action modal
                var dismissActionPanel = $A.get("e.force:closeQuickAction");
                if (dismissActionPanel) {
                    dismissActionPanel.fire();
                }

            } else {
                var errors = response.getError();
                alert('Error syncing: ' + JSON.stringify(errors));
            }
        });
        
        $A.enqueueAction(action);
    }
})