@isTest
private class TanePreferenceControllerTest {
    
    @testSetup
    static void setupData() {
        
        Id personRtId = [
            SELECT Id 
            FROM RecordType 
            WHERE SObjectType = 'Account' 
            AND IsPersonType = true 
            LIMIT 1
        ].Id;
        
        Account acc = new Account(
            RecordTypeId = personRtId,
        FirstName = 'Existing',
        LastName = 'User',
        PersonEmail = 'existing@test.com',
        Phone = '5511111111'
            );
        insert acc;
        
        Lead lead = new Lead(
            FirstName = 'Lead',
        LastName = 'User',
        Email = 'lead@test.com',
        Company = 'Test Company',
        Phone = '5522222222'
            );
        insert lead;
    }
    
    private static Map<String, Object> basePayload() {
        return new Map<String, Object>{
            'privacyAccepted' => true,
            'storePref' => 'Presidente Masaryk',
            'firstName' => 'Test',
            'lastName' => 'User'
        };
    }
    
    @isTest
    static void testSavePreferences_insertNewLead() {
        
        Map<String, Object> payload = basePayload();
        payload.putAll(new Map<String, Object>{
            'firstName' => 'Juan',
            'lastName' => 'Perez',
            'email' => 'juan@test.com',
            'phone' => '5533333333',
            'birthday' => Date.today(),
            'chEmail' => true
        });
        
        String jsonPayload = JSON.serialize(payload);
        
        Test.startTest();
        String resultId = TanePreferenceController.savePreferences(jsonPayload);
        Test.stopTest();
        
        System.assertNotEquals(null, resultId);
        
        Lead l = [
            SELECT FirstName, Email 
            FROM Lead 
            WHERE Id = :resultId
        ];
        
        System.assertEquals('Juan', l.FirstName);
        System.assertEquals('juan@test.com', l.Email);
    }
    
    @isTest
    static void testSavePreferences_updateExistingAccount() {
        
        Map<String, Object> payload = basePayload();
        payload.putAll(new Map<String, Object>{
            'firstName' => 'Updated',
            'lastName' => 'User',
            'email' => 'existing@test.com',
            'phone' => '5555555555',
            'chEmail' => false
        });
        
        String jsonPayload = JSON.serialize(payload);
        
        Test.startTest();
        String resultId = TanePreferenceController.savePreferences(jsonPayload);
        Test.stopTest();
        
        Account acc = [
            SELECT FirstName, PersonEmail, PersonHasOptedOutOfEmail
            FROM Account
            WHERE Id = :resultId
        ];
        
        System.assertEquals('Updated', acc.FirstName);
        System.assertEquals(true, acc.PersonHasOptedOutOfEmail);
    }
    
    @isTest
    static void testSavePreferences_updateExistingLead() {
        
        Map<String, Object> payload = basePayload();
        payload.putAll(new Map<String, Object>{
            'firstName' => 'LeadUpdated',
            'lastName' => 'User',
            'email' => 'lead@test.com',
            'phone' => '5522222222'
        });
        
        String jsonPayload = JSON.serialize(payload);
        
        Test.startTest();
        String resultId = TanePreferenceController.savePreferences(jsonPayload);
        Test.stopTest();
        
        Lead l = [
            SELECT FirstName
            FROM Lead
            WHERE Id = :resultId
        ];
        
        System.assertEquals('LeadUpdated', l.FirstName);
    }
    
    @isTest
    static void testSavePreferences_withRecordId_priority() {
        
        Account acc = [
            SELECT Id, PersonEmail 
            FROM Account 
            WHERE PersonEmail = 'existing@test.com' 
            LIMIT 1
        ];
        
        Map<String, Object> payload = basePayload();
        payload.putAll(new Map<String, Object>{
            'recordId' => acc.Id,
            'firstName' => 'PriorityUpdate',
            'lastName' => 'User',
            'email' => 'SHOULD_NOT_OVERRIDE@test.com'
        });
        
        String jsonPayload = JSON.serialize(payload);
        
        Test.startTest();
        String resultId = TanePreferenceController.savePreferences(jsonPayload);
        Test.stopTest();
        
        Account updated = [
            SELECT FirstName, PersonEmail 
            FROM Account 
            WHERE Id = :resultId
        ];
        
        System.assertEquals('PriorityUpdate', updated.FirstName);
        System.assertEquals(
            'SHOULD_NOT_OVERRIDE@test.com'.toLowerCase(),
        updated.PersonEmail
            );
    }
    
    @isTest
    static void testSavePreferences_withSignature() {
        
        String base64 = 'data:image/png;base64,' + EncodingUtil.base64Encode(Blob.valueOf('test'));
        
        Map<String, Object> payload = basePayload();
        payload.putAll(new Map<String, Object>{
            'firstName' => 'Firma',
            'lastName' => 'Test',
            'email' => 'firma@test.com',
            'chEmail' => true,
            'signatureBase64' => base64
        });
        
        String jsonPayload = JSON.serialize(payload);
        
        Test.startTest();
        String recordId = TanePreferenceController.savePreferences(jsonPayload);
        Test.stopTest();
        
        List<ContentVersion> files = [
            SELECT Id, FirstPublishLocationId
            FROM ContentVersion
            WHERE FirstPublishLocationId = :recordId
        ];
        
        System.assert(files.size() > 0);
    }
    
    @isTest
    static void testCheckDuplicateExists() {
        
        Test.startTest();
        Boolean existsEmail = TanePreferenceController.checkDuplicateExists('existing@test.com', null);
        Boolean existsPhone = TanePreferenceController.checkDuplicateExists(null, '5522222222');
        Boolean notExists = TanePreferenceController.checkDuplicateExists('new@test.com', '0000000000');
        Test.stopTest();
        
        System.assertEquals(true, existsEmail);
        System.assertEquals(true, existsPhone);
        System.assertEquals(false, notExists);
    }
    
    @isTest
    static void testSavePreferences_emptyPayload() {
        
        Test.startTest();
        Boolean exceptionThrown = false;
        
        try {
            TanePreferenceController.savePreferences('');
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        
        Test.stopTest();
        
        System.assert(exceptionThrown, 'Expected AuraHandledException was not thrown');
    }
}