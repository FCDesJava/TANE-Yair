@isTest
private class SOBTransactionAmountBatchTest {
    @testSetup
    static void setup() {
        TriggerBypass.bypassAccount = true;
        
        // 1. Clientes
        Account accRetail = new Account(Name = 'Cliente Individual TANE');
        insert accRetail;
        
        Account accMixto = new Account(Name = 'Cliente Mixto');
        insert accMixto;
        
        // 2. Oportunidades RETAIL (Quitamos IsWon, el StageName 'Closed Won' hace el trabajo)
        insert new List<Opportunity>{
            new Opportunity(Name = 'Anillo Plata', AccountId = accRetail.Id, Amount = 100000, StageName = 'Closed Won', CloseDate = Date.today()),
            new Opportunity(Name = 'Venta Normal', AccountId = accMixto.Id, Amount = 50000, StageName = 'Closed Won', CloseDate = Date.today())
        };
        
        // 3. Oportunidades EXCLUIDAS (Filtros OR)
        insert new List<Opportunity>{
            new Opportunity(Name = 'VC001-Venta Corporativa', AccountId = accMixto.Id, Amount = 1000000, StageName = 'Closed Won', CloseDate = Date.today()),
            new Opportunity(Name = 'VC999999', AccountId = accRetail.Id, Amount = 2000000, StageName = 'Closed Won', CloseDate = Date.today()),
            new Opportunity(Name = 'Regalos Fin de Año', AccountId = accMixto.Id, Amount = 300000, StageName = 'Closed Won', CloseDate = Date.today(), Tienda_de_Venta_PL__c = 'Ventas Corporativas')
        };
        
        TriggerBypass.bypassAccount = false;
    }

    @isTest
    static void testSegmentacionPurificada() {
        Test.startTest();
        SOBTransactionAmountBatch batch = new SOBTransactionAmountBatch();
        Database.executeBatch(batch);
        Test.stopTest();
        
        Account retail = [SELECT Monto_Transacciones_2023_2025_c__c FROM Account WHERE Name = 'Cliente Individual TANE' LIMIT 1];
        System.assertEquals(100000, retail.Monto_Transacciones_2023_2025_c__c, 'Debe ignorar el folio VC');
        
        Account mixto = [SELECT Monto_Transacciones_2023_2025_c__c FROM Account WHERE Name = 'Cliente Mixto' LIMIT 1];
        System.assertEquals(50000, mixto.Monto_Transacciones_2023_2025_c__c, 'Debe ignorar ventas VC y tienda corporativa');
    }
}