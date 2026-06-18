public virtual class TriggerHandler {
    // Static sets for recursion prevention
    private static Set<String> beforeInsertExecuted = new Set<String>();
    private static Set<String> beforeUpdateExecuted = new Set<String>();
    private static Set<String> beforeDeleteExecuted = new Set<String>();
    private static Set<String> afterInsertExecuted = new Set<String>();
    private static Set<String> afterUpdateExecuted = new Set<String>();
    private static Set<String> afterDeleteExecuted = new Set<String>();
    private static Set<String> afterUndeleteExecuted = new Set<String>();
    
    // Context properties
    @TestVisible protected List<SObject> newList;
    @TestVisible protected List<SObject> oldList;
    @TestVisible protected Map<Id, SObject> newMap;
    @TestVisible protected Map<Id, SObject> oldMap;
    @TestVisible protected Boolean isExecuting;
    @TestVisible protected Boolean isInsert;
    @TestVisible protected Boolean isUpdate;
    @TestVisible protected Boolean isDelete;
    @TestVisible protected Boolean isUndelete;
    @TestVisible protected Boolean isBefore;
    @TestVisible protected Boolean isAfter;
    @TestVisible protected Integer size;
    
    // Constructor sets context
    public TriggerHandler() {
        this.setTriggerContext();
    }
    
    // Main execution method
    public void run() {
        if (!validateRun()) {
            return;
        }
        
        String handlerName = getHandlerName();
        
        if (this.isBefore) {
            if (this.isInsert && !beforeInsertExecuted.contains(handlerName)) {
                beforeInsertExecuted.add(handlerName);
                this.beforeInsert();
            } else if (this.isUpdate && !beforeUpdateExecuted.contains(handlerName)) {
                beforeUpdateExecuted.add(handlerName);
                this.beforeUpdate();
            } else if (this.isDelete && !beforeDeleteExecuted.contains(handlerName)) {
                beforeDeleteExecuted.add(handlerName);
                this.beforeDelete();
            }
        }
        
        if (this.isAfter) {
            if (this.isInsert && !afterInsertExecuted.contains(handlerName)) {
                afterInsertExecuted.add(handlerName);
                this.afterInsert();
            } else if (this.isUpdate && !afterUpdateExecuted.contains(handlerName)) {
                afterUpdateExecuted.add(handlerName);
                this.afterUpdate();
            } else if (this.isDelete && !afterDeleteExecuted.contains(handlerName)) {
                afterDeleteExecuted.add(handlerName);
                this.afterDelete();
            } else if (this.isUndelete && !afterUndeleteExecuted.contains(handlerName)) {
                afterUndeleteExecuted.add(handlerName);
                this.afterUndelete();
            }
        }
    }
    
    // Virtual methods for override by specific handlers
    protected virtual void beforeInsert() {}
    protected virtual void beforeUpdate() {}
    protected virtual void beforeDelete() {}
    protected virtual void afterInsert() {}
    protected virtual void afterUpdate() {}
    protected virtual void afterDelete() {}
    protected virtual void afterUndelete() {}
    
    // Context setup
    @TestVisible
    private void setTriggerContext() {
        this.isExecuting = Trigger.isExecuting;
        
        if (!this.isExecuting) {
            this.isInsert = false;
            this.isUpdate = false;
            this.isDelete = false;
            this.isUndelete = false;
            this.isBefore = false;
            this.isAfter = false;
            return;
        }
        
        this.isInsert = Trigger.isInsert;
        this.isUpdate = Trigger.isUpdate;
        this.isDelete = Trigger.isDelete;
        this.isUndelete = Trigger.isUndelete;
        this.isBefore = Trigger.isBefore;
        this.isAfter = Trigger.isAfter;
        this.newList = Trigger.new;
        this.oldList = Trigger.old;
        this.newMap = Trigger.newMap;
        this.oldMap = Trigger.oldMap;
        this.size = Trigger.size;
    }
    
    // Validation
    @TestVisible
    private Boolean validateRun() {
        if (!this.isExecuting) {
            throw new TriggerHandlerException('Trigger handler called outside of Trigger context');
        }
        return true;
    }
    
    // Get unique handler name for recursion tracking
    @TestVisible
    private String getHandlerName() {
        return String.valueOf(this).substring(0, String.valueOf(this).indexOf(':'));
    }
    
    // Static methods for testing and utility
    @TestVisible
    public static void clearAllExecuted() {
        beforeInsertExecuted.clear();
        beforeUpdateExecuted.clear();
        beforeDeleteExecuted.clear();
        afterInsertExecuted.clear();
        afterUpdateExecuted.clear();
        afterDeleteExecuted.clear();
        afterUndeleteExecuted.clear();
    }
    
    // Custom exception class
    public class TriggerHandlerException extends Exception {}
}
