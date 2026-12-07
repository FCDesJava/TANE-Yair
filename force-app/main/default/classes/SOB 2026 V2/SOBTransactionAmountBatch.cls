global class SOBTransactionAmountBatch implements Database.Batchable<SObject>, Schedulable {
    
    global void execute(SchedulableContext sc) {
        Database.executeBatch(new SOBTransactionAmountBatch(), 200);
    }

    global Database.QueryLocator start(Database.BatchableContext bc) {
        return Database.getQueryLocator('SELECT Id, Monto_Transacciones_2023_2025_c__c FROM Account');
    }

    global void execute(Database.BatchableContext bc, List<Account> scope) {
        Set<Id> accIds = new Set<Id>();
        for(Account acc : scope) accIds.add(acc.Id);

        Map<Id, Decimal> accountTotals = new Map<Id, Decimal>();
        
        // FILTRO DE DINERO: Sumamos solo ventas que NO sean folios corporativos/especiales
        for (AggregateResult ar : [
            SELECT AccountId, SUM(Amount) total
            FROM Opportunity
            WHERE AccountId IN :accIds 
              AND IsWon = true 
              AND CloseDate >= 2023-01-01 AND CloseDate <= 2025-12-31
              AND (NOT Name LIKE 'VC%') 
              AND (NOT Name LIKE 'DC%') 
              AND Tienda_de_Venta_PL__c != 'Ventas Corporativas'
            GROUP BY AccountId
        ]) {
            accountTotals.put((Id)ar.get('AccountId'), (Decimal)ar.get('total'));
        }

        List<Account> toUpdate = new List<Account>();
        for (Account acc : scope) {
            Decimal nuevoMonto = accountTotals.containsKey(acc.Id) ? accountTotals.get(acc.Id) : 0;
            if (acc.Monto_Transacciones_2023_2025_c__c != nuevoMonto) {
                acc.Monto_Transacciones_2023_2025_c__c = nuevoMonto;
                toUpdate.add(acc);
            }
        }

        if (!toUpdate.isEmpty()) {
            TriggerBypass.bypassAccount = true;
            Database.update(toUpdate, false);
            TriggerBypass.bypassAccount = false;
        }
    }

    global void finish(Database.BatchableContext bc) {
        Database.executeBatch(new SOBSegmentationBatch(), 200);
    }
}