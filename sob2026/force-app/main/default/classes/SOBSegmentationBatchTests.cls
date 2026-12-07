@isTest
private class SOBSegmentationBatchTests {

  @testSetup
  static void setupTestData() {
    TriggerBypass.bypassAccount = true; // Blindaje contra triggers externos
    Profile p = [SELECT Id FROM Profile WHERE Name = 'Standard User' LIMIT 1];

    // Creamos el usuario especial alineado exactamente con la query del Batch
    User sofia = new User(
      Alias = 'scalde', Email = 'sofiacalderon@test.com', EmailEncodingKey = 'UTF-8',
      FirstName = 'Sofia', LastName = 'Calderon', LanguageLocaleKey = 'en_US', 
      LocaleSidKey = 'en_US', ProfileId = p.Id, TimeZoneSidKey = 'America/Mexico_City', 
      UserName = 'sofia.calderon.' + DateTime.now().getTime() + '@test.com'
    );
    insert sofia;

    // Configuración del total global para evitar división por cero en el Pareto
    insert new Agregado_SOB__c(
        SetupOwnerId = UserInfo.getOrganizationId(), 
        Total_Venta__c = 1850
    );
    
    Account nuevoCliente = new Account(Name = 'Nuevo Cliente', Monto_Transacciones_2023_2025__c = 0);

    List<Account> accts = new List<Account>{
      new Account(Name = 'A1', Monto_Transacciones_2023_2025__c = 500),
      new Account(Name = 'A2', Monto_Transacciones_2023_2025__c = 400),
      new Account(Name = 'A3', Monto_Transacciones_2023_2025__c = 300),
      new Account(Name = 'A4', Monto_Transacciones_2023_2025__c = 200),
      new Account(Name = 'A5', Monto_Transacciones_2023_2025__c = 100),
      
      // REGLA ESTRICTA: $0 en periodo 23-25 y $0 en 2026 -> INACTIVO
      new Account(Name = 'Zero', Monto_Transacciones_2023_2025__c = 0),
      
      // Cuenta Excluded: Tiene monto ($999), por ende no es Inactiva. Al ser de Sofia va a Ventas Corporativas.
      new Account(Name = 'Excluded', Monto_Transacciones_2023_2025__c = 999, Asesor_Preferido__c = sofia.Id),
      
      nuevoCliente, 
      new Account(Name = 'Recurrente Con 2026', Monto_Transacciones_2023_2025__c = 350)
    };
    insert accts;

    // Oportunidad 2026 para mover a "Nuevo Cliente" al segmento NUEVO
    Opportunity opp2026 = new Opportunity(
        Name = 'Venta 2026 - Nuevo Cliente',
        AccountId = nuevoCliente.Id,
        StageName = 'Closed Won', 
        CloseDate = Date.newInstance(2026, 6, 15) 
    );
    insert opp2026;

    TriggerBypass.bypassAccount = false;
  }

  @IsTest
  static void testBatchExecution() {
    // Inicializamos el Batch
    SOBSegmentationBatch batch = new SOBSegmentationBatch();
    
    // Forzamos al Batch en memoria a reconocer al usuario que acabamos de crear en el Setup
    User sofiaTest = [SELECT Id FROM User WHERE Email = 'sofiacalderon@test.com' LIMIT 1];
    batch.excludedAdvisorIds.add(sofiaTest.Id);

    Test.startTest();
    Database.executeBatch(batch, 200);
    Test.stopTest();

    Map<String, Account> accMap = new Map<String, Account>();
    for (Account a : [SELECT Name, Segmento_SOB__c FROM Account]) accMap.put(a.Name, a);

    // CORRECCIÓN DE ASERCIONES BAJO NUEVA REGLA DE NEGOCIO:
    System.assertEquals('Ventas Corporativas', accMap.get('Excluded').Segmento_SOB__c, 'Cuenta con monto asignada a Sofia Calderon debe ser Ventas Corporativas');
    System.assertEquals('INACTIVO', accMap.get('Zero').Segmento_SOB__c, 'Cuenta con cero absoluto en ambos periodos debe ser INACTIVO');
    System.assertEquals('NUEVO', accMap.get('Nuevo Cliente').Segmento_SOB__c, 'Cuenta con oportunidad en 2026 debe ser NUEVO');
    
    // Distribución del Pareto Puro
    System.assertEquals('POTENTIAL', accMap.get('A1').Segmento_SOB__c);
    System.assertEquals('GOOD CLIENT', accMap.get('A2').Segmento_SOB__c);
    System.assertEquals('GOOD CLIENT', accMap.get('A3').Segmento_SOB__c); 
    System.assertEquals('NORMAL CLIENT', accMap.get('A4').Segmento_SOB__c);
    System.assertEquals('NORMAL CLIENT', accMap.get('A5').Segmento_SOB__c);
  }
}