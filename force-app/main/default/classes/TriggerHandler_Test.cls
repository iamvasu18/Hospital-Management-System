@isTest
private class TriggerHandler_Test {

    @isTest
    static void testBeforeInsert() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        Account insertedAcc = [
            SELECT Id, Name
            FROM Account
            WHERE Id = :acc.Id
        ];

        System.assertEquals('Test Account', insertedAcc.Name);
    }

    @isTest
    static void testAfterInsert() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        System.assertNotEquals(null, acc.Id);
    }

    @isTest
    static void testBeforeUpdate() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        acc.Name = 'Updated Name';
        update acc;

        Account updatedAcc = [
            SELECT Name
            FROM Account
            WHERE Id = :acc.Id
        ];

        System.assertEquals('Updated Name', updatedAcc.Name);
    }

    @isTest
    static void testAfterUpdate() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        acc.Name = 'Updated Name';
        update acc;

        System.assertEquals('Updated Name', acc.Name);
    }

    @isTest
    static void testBeforeDelete() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        delete acc;

        Integer countAcc = [
            SELECT Count()
            FROM Account
            WHERE Id = :acc.Id
            ALL ROWS
        ];

        System.assertEquals(1, countAcc);
    }

    @isTest
    static void testAfterDelete() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        delete acc;

        Account deletedAcc = [
            SELECT IsDeleted
            FROM Account
            WHERE Id = :acc.Id
            ALL ROWS
        ];

        System.assertEquals(true, deletedAcc.IsDeleted);
    }

    @isTest
    static void testAfterUndelete() {
        Account acc = new Account(Name='Test Account');
        insert acc;

        delete acc;
        undelete acc;

        Account restoredAcc = [
            SELECT IsDeleted
            FROM Account
            WHERE Id = :acc.Id
        ];

        System.assertEquals(false, restoredAcc.IsDeleted);
    }

    @isTest
    static void testBulkHandling() {
        List<Account> accounts = new List<Account>();

        for(Integer i = 0; i < 200; i++) {
            accounts.add(new Account(Name='Bulk Account ' + i));
        }

        insert accounts;

        Integer countAcc = [
            SELECT Count()
            FROM Account
            WHERE Name LIKE 'Bulk Account%'
        ];

        System.assertEquals(200, countAcc);
    }
}
