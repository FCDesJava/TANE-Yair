/**
 * @description       : Calcula Monto (23-25), Asesor y Sucursal Preferida. 
 * Si no hay compras en el periodo, blanquea las preferencias.
 * @author            : Tony Stark (IA)
 **/
global class SOBTransactionAmountBatch implements Database.Batchable<SObject>, Schedulable {
  
  global void execute(SchedulableContext sc) {
    Database.executeBatch(new SOBTransactionAmountBatch(), 200);
  }

  global Database.QueryLocator start(Database.BatchableContext bc) {
    return Database.getQueryLocator(
      'SELECT Id, Monto_Transacciones_2023_2025__c, Asesor_Preferido__c, Sucursal_Preferida__c FROM Account'
    );
  }

  global void execute(Database.BatchableContext bc, List<Account> scope) {
    Set<Id> accIds = new Set<Id>();
    for (Account acc : scope) {
      accIds.add(acc.Id);
    }

    Map<Id, Decimal> accountTotals = new Map<Id, Decimal>();
    Map<Id, Map<Id, Integer>> advisorFrequencies = new Map<Id, Map<Id, Integer>>();
    Map<Id, Map<String, Integer>> branchFrequencies = new Map<Id, Map<String, Integer>>();

    // Filtros
    List<String> forbiddenPrefixes = new List<String>{'FF%', 'AC%', 'EB%', 'US%', 'VI%', 'HT%', 'FG%', 'TR%', 'VE%'};
    List<String> excludeDigital = new List<String>{'%eph.com%'};

    // EL NÚCLEO: Solo oportunidades ganadas del periodo 2023-2025
    List<Opportunity> oppList = [
      SELECT AccountId, Amount, OwnerId, Tienda_de_Venta_PL__c
      FROM Opportunity
      WHERE AccountId IN :accIds
        AND IsWon = TRUE
        AND CloseDate >= 2023-01-01
        AND CloseDate <= 2025-12-31
        AND (NOT Name LIKE :forbiddenPrefixes)
        AND (NOT Tienda_de_Venta_PL__c LIKE :excludeDigital)
        AND Account.Cliente_en_VENTANE__c != '12906' 
        AND (NOT Account.Name LIKE '%S.A.%')
        AND (NOT Account.Name LIKE '%SAPI%')
        AND (NOT Account.Name LIKE '%CORPORATIVO%')
        AND (NOT Account.Name LIKE '%ASOCIACION%')
    ];

    // Contabilizar en memoria
    for (Opportunity opp : oppList) {
      Id accId = opp.AccountId;
      Decimal amount = opp.Amount != null ? opp.Amount : 0;
      
      accountTotals.put(accId, (accountTotals.containsKey(accId) ? accountTotals.get(accId) : 0) + amount);

      if (opp.OwnerId != null) {
        if (!advisorFrequencies.containsKey(accId)) advisorFrequencies.put(accId, new Map<Id, Integer>());
        Map<Id, Integer> advMap = advisorFrequencies.get(accId);
        advMap.put(opp.OwnerId, (advMap.containsKey(opp.OwnerId) ? advMap.get(opp.OwnerId) : 0) + 1);
      }

      if (opp.Tienda_de_Venta_PL__c != null) {
        if (!branchFrequencies.containsKey(accId)) branchFrequencies.put(accId, new Map<String, Integer>());
        Map<String, Integer> branchMap = branchFrequencies.get(accId);
        branchMap.put(opp.Tienda_de_Venta_PL__c, (branchMap.containsKey(opp.Tienda_de_Venta_PL__c) ? branchMap.get(opp.Tienda_de_Venta_PL__c) : 0) + 1);
      }
    }

    List<Account> toUpdate = new List<Account>();

    // Asignar ganadores a las cuentas
    for (Account acc : scope) {
      Boolean accChanged = false;
      Decimal nuevoMonto = accountTotals.containsKey(acc.Id) ? accountTotals.get(acc.Id) : 0;
      
      // Asignar Monto
      if (acc.Monto_Transacciones_2023_2025__c != nuevoMonto) {
        acc.Monto_Transacciones_2023_2025__c = nuevoMonto;
        accChanged = true;
      }

      // Asignar Asesor (Si no tiene monto, queda en null)
      Id winnerAdvisor = null;
      if (nuevoMonto > 0 && advisorFrequencies.containsKey(acc.Id)) {
        Integer maxCount = 0;
        for (Id advId : advisorFrequencies.get(acc.Id).keySet()) {
          if (advisorFrequencies.get(acc.Id).get(advId) > maxCount) {
            maxCount = advisorFrequencies.get(acc.Id).get(advId);
            winnerAdvisor = advId;
          }
        }
      }
      if (acc.Asesor_Preferido__c != winnerAdvisor) {
        acc.Asesor_Preferido__c = winnerAdvisor;
        accChanged = true;
      }

      // Asignar Sucursal (Si no tiene monto, queda en null)
      String winnerBranch = null;
      if (nuevoMonto > 0 && branchFrequencies.containsKey(acc.Id)) {
        Integer maxCount = 0;
        for (String branchName : branchFrequencies.get(acc.Id).keySet()) {
          if (branchFrequencies.get(acc.Id).get(branchName) > maxCount) {
            maxCount = branchFrequencies.get(acc.Id).get(branchName);
            winnerBranch = branchName;
          }
        }
      }
      if (acc.Sucursal_Preferida__c != winnerBranch) {
        acc.Sucursal_Preferida__c = winnerBranch;
        accChanged = true;
      }

      if (accChanged) toUpdate.add(acc);
    }

    if (!toUpdate.isEmpty()) {
      TriggerBypass.bypassAccount = true;
      try {
        Database.update(toUpdate, false);
      } finally {
        TriggerBypass.bypassAccount = false;
      }
    }
  }

  global void finish(Database.BatchableContext bc) {
    System.debug('✅ Cálculo de Montos y Preferencias finalizado.');
  }
}