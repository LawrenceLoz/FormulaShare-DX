/**
*Copyright 2026 Lawrence Newcombe
*
*Permission is hereby granted, free of charge, to any person obtaining a copy
*of this software and associated documentation files (the "Software"), to deal
*in the Software without restriction, including without limitation the rights
*to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies
*of the Software, and to permit persons to whom the Software is furnished to do
*so, subject to the following conditions:
*
*The above copyright notice and this permission notice shall be included in all
*copies or substantial portions of the Software.
*
*THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
*IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS
*FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR
*COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER
*IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN
*CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
**/

// Verifies that sharing-calculation queries see records the running user has no access to.
// FormulaShare_Log__c has a Private sharing model. Logs are inserted by the FormulaShare admin user
// and queried as a second Minimum Access user with no permission sets (so no View All and no
// ownership). A with sharing query from this class confirms the record is genuinely invisible
// to that user, so the selectors can only find it if they run without sharing.
@IsTest
public with sharing class FormulaShareWithoutSharingQueryTest {

    private static final String RESTRICTED_ALIAS = 'sdfsRstr';

    @TestSetup
    static void setup() {
        // System Admin profile required: test inserts Apex managed shares (FormulaShare_Log__Share)
        FormulaShareTestUtils.setupAdmin(true);

        // Second user with no FormulaShare permission sets and no access to the admin's logs
        List<Profile> pList = [SELECT Id FROM Profile WHERE Name = 'Minimum Access - Salesforce' WITH USER_MODE];
        if(pList.isEmpty()) {
            pList = [SELECT Id FROM Profile WHERE Name = 'Standard User' WITH USER_MODE];
        }
        User restricted = new User(
            Username = 'sdfsrestricted.' + Math.random() + '@' + UserInfo.getOrganizationId() + '.sfdcOrg',
            Alias = RESTRICTED_ALIAS,
            Email = 'sdfsrestricted@example.com',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Restricted',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            ProfileId = pList[0].Id,
            TimeZoneSidKey = 'America/Los_Angeles'
        );
        insert as user restricted;

        // Log owned by admin, plus an Apex managed share to the admin (not visible to the restricted user)
        System.runAs(FormulaShareTestUtils.getAdmin()) {
            FormulaShare_Log__c log = new FormulaShare_Log__c();
            insert as user log;
            FormulaShare_Log__Share share = FormulaShareTestDataFactory.getShareForBatchLog(log.Id, UserInfo.getUserId(), 'Read');
            // Apex managed share (custom row cause) inserted in system mode, as FormulaShare does
            insert as system share;
        }
    }

    private static User getRestrictedUser() {
        return [SELECT Id FROM User WHERE Alias = :RESTRICTED_ALIAS WITH USER_MODE LIMIT 1];
    }

    private static Id getLogId() {
        return [SELECT Id FROM FormulaShare_Log__c WITH USER_MODE LIMIT 1].Id;
    }

    // Confirms the precondition: the restricted user can't see the log with sharing enforced
    private static void assertLogInvisibleWithSharing(Id logId) {
        List<FormulaShare_Log__c> visible = [SELECT Id FROM FormulaShare_Log__c WHERE Id = :logId WITH SYSTEM_MODE];
        Assert.isTrue(visible.isEmpty(), 'Precondition failed: restricted user should not be able to see the log with sharing');
    }


    @IsTest
    static void selectWithFields_returnsRecordUserCannotSee() {
        Id logId;
        System.runAs(FormulaShareTestUtils.getAdmin()) {
            logId = getLogId();
        }

        System.runAs(getRestrictedUser()) {
            assertLogInvisibleWithSharing(logId);

            Test.startTest();
            FormulaShareSObjectsSelector selector = new FormulaShareSObjectsSelector(FormulaShare_Log__c.SObjectType);
            List<SObject> results = selector.selectWithFields(new Set<Id>{ logId });
            Test.stopTest();

            Assert.areEqual(1, results.size(), 'Selector should find the log regardless of the running user\'s sharing');
            Assert.areEqual(logId, results[0].Id, 'Selector should return the requested log');
        }
    }

    @IsTest
    static void selectAllLocator_includesRecordUserCannotSee() {
        Id logId;
        System.runAs(FormulaShareTestUtils.getAdmin()) {
            logId = getLogId();
        }

        System.runAs(getRestrictedUser()) {
            assertLogInvisibleWithSharing(logId);

            Test.startTest();
            FormulaShareSObjectsSelector selector = new FormulaShareSObjectsSelector(FormulaShare_Log__c.SObjectType);
            Database.QueryLocatorIterator it = selector.selectAllLocator().iterator();
            Set<Id> foundIds = new Set<Id>();
            while(it.hasNext()) {
                foundIds.add(it.next().Id);
            }
            Test.stopTest();

            Assert.isTrue(foundIds.contains(logId), 'Batch query locator should include records the running user can\'t see');
        }
    }

    @IsTest
    static void sharesSelector_returnsSharesOnRecordUserCannotSee() {
        Id logId;
        System.runAs(FormulaShareTestUtils.getAdmin()) {
            logId = getLogId();
        }

        System.runAs(getRestrictedUser()) {
            assertLogInvisibleWithSharing(logId);

            Test.startTest();
            FormulaShareSObjectSharesSelector selector = new FormulaShareSObjectSharesSelector(
                FormulaShare_Log__Share.SObjectType, FormulaShare_Log__c.SObjectType);
            String parentIdsString = FormulaShareUtilities.buildStringFromSetQuotes(new Set<Id>{ logId });
            String rowCausesString = FormulaShareUtilities.buildStringFromSetQuotes(
                new Set<String>{ FormulaShareTestUtils.batchLogRowCause });
            List<SObject> shares = selector.selectByParentIdsAndRowCauses(parentIdsString, rowCausesString);
            Test.stopTest();

            Assert.areEqual(1, shares.size(), 'Shares selector should find existing shares on records the running user can\'t see');
            Assert.areEqual(logId, shares[0].get('ParentId'), 'Share should be for the requested log');
        }
    }

    @IsTest
    static void queryWithBinds_returnsRecordUserCannotSee() {
        Id logId;
        System.runAs(FormulaShareTestUtils.getAdmin()) {
            logId = getLogId();
        }

        System.runAs(getRestrictedUser()) {
            assertLogInvisibleWithSharing(logId);

            Test.startTest();
            Set<Id> logIds = new Set<Id>{ logId };
            List<SObject> results = FormulaShareWithoutSharingQuery.queryWithBinds(
                'SELECT Id FROM ' + FormulaShare_Log__c.SObjectType.getDescribe().getName() + ' WHERE Id IN :logIds',
                new Map<String,Object>{ 'logIds' => logIds });
            Test.stopTest();

            Assert.areEqual(1, results.size(), 'queryWithBinds should find the log regardless of the running user\'s sharing');
        }
    }
}
