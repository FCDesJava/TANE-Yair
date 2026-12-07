global class SOBSegmentationBatch implements Database.Batchable<SObject>, Database.Stateful {

    global Decimal totalVentaRetailGlobal = 0;
    global Decimal montoAcumuladoCorriente = 0;

    global Database.QueryLocator start(Database.BatchableContext bc) {
        // 1. Calculamos el total global EXCLUYENDO a las cuentas de Grecia
        AggregateResult ar = [
            SELECT SUM(Monto_Transacciones_2023_2025_c__c) total 
            FROM Account 
            WHERE Monto_Transacciones_2023_2025_c__c > 0
              AND Owner.Name != 'Grecia Guerrero'
        ];
        totalVentaRetailGlobal = (Decimal) ar.get('total');
        if (totalVentaRetailGlobal == null || totalVentaRetailGlobal == 0) totalVentaRetailGlobal = 1;

        // 2. Traemos las cuentas ordenadas, pero saltándonos a Grecia Guerrero por completo
        return Database.getQueryLocator([
            SELECT Id, Monto_Transacciones_2023_2025_c__c, Segmento_SOB__c, Owner.Name 
            FROM Account
            WHERE Monto_Transacciones_2023_2025_c__c > 0
              AND Owner.Name != 'Grecia Guerrero'
            ORDER BY Monto_Transacciones_2023_2025_c__c DESC
        ]);
    }

    global void execute(Database.BatchableContext bc, List<Account> scope) {
        TriggerBypass.bypassAccount = true; 
        try {
            List<Account> updates = new List<Account>();
            for (Account acc : scope) {
                Decimal monto = acc.Monto_Transacciones_2023_2025_c__c;
                
                montoAcumuladoCorriente += monto;
                Decimal porcentajePareto = montoAcumuladoCorriente / totalVentaRetailGlobal;

                String nuevoSegmento;
                if (porcentajePareto <= 0.10) nuevoSegmento = 'TOP';
                else if (porcentajePareto <= 0.25) nuevoSegmento = 'HIGH POTENTIAL';
                else if (porcentajePareto <= 0.50) nuevoSegmento = 'POTENTIAL';
                else if (porcentajePareto <= 0.75) nuevoSegmento = 'GOOD CLIENT';
                else nuevoSegmento = 'NORMAL CLIENT';

                if (acc.Segmento_SOB__c != nuevoSegmento) {
                    acc.Segmento_SOB__c = nuevoSegmento;
                    updates.add(acc);
                }
            }
            if (!updates.isEmpty()) {
                Database.update(updates, false);
            }
        } finally {
            TriggerBypass.bypassAccount = false;
        }
    }

    global void finish(Database.BatchableContext bc) {
        System.debug('✅ Segmentación purificada completada.');
    }
}