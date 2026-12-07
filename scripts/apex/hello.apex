// --- SCRIPT DE AUDITORÍA TANE ---
// Diseñado para Yair Vega - Validación de Impacto en Cuentas

Set<String> excluidos = new Set<String>{'EXTRANJERO MOSTRADOR'};
Map<Id, Id> afinidadMap = new Map<Id, Id>();

// 1. Identificar dueños por transacciones (Afinidad)
for(AggregateResult ar : [SELECT AccountId, OwnerId, COUNT(Id) total 
                          FROM Opportunity 
                          WHERE Account.Name NOT IN :excluidos 
                          GROUP BY AccountId, OwnerId 
                          ORDER BY AccountId, COUNT(Id) DESC]) {
    Id accId = (Id)ar.get('AccountId');
    if(!afinidadMap.containsKey(accId)) {
        afinidadMap.put(accId, (Id)ar.get('OwnerId'));
    }
}

// 2. Cargar datos de usuarios y líderes para el reporte
Map<Id, User> userMap = new Map<Id, User>([SELECT Id, Name, IsActive, Sucursal__c FROM User]);
Map<String, User> leaderMap = new Map<String, User>();
for(User u : [SELECT Id, Name, Sucursal__c, UserRole.Name FROM User 
              WHERE IsActive = true AND (Profile.Name LIKE '%Liderazgo%' OR UserRole.Name LIKE '%GERENTE%')]) {
    if(u.Sucursal__c != null) leaderMap.put(u.Sucursal__c, u);
}

// 3. Análisis de Discrepancias
List<Account> cuentasParaAnalizar = [SELECT Id, Name, OwnerId, Owner.Name FROM Account WHERE Id IN :afinidadMap.keySet()];
Integer totalCuentasConVentas = cuentasParaAnalisis.size();
Integer totalCambiosNecesarios = 0;

System.debug('📊 --- REPORTE DE AUDITORÍA DE CARTERA TANE ---');

for(Account acc : cuentasParaAnalisis) {
    Id sugeridoId = afinidadMap.get(acc.Id);
    User candidato = userMap.get(sugeridoId);
    Id finalTargetId;
    String motivo;

    if(candidato.IsActive) {
        finalTargetId = candidato.Id;
        motivo = 'Vendedor con más ventas (Activo)';
    } else {
        User leader = leaderMap.get(candidato.Sucursal__c);
        finalTargetId = (leader != null) ? leader.Id : acc.OwnerId;
        motivo = 'Vendedor Inactivo - Fallback a Gerente de: ' + candidato.Sucursal__c;
    }

    if(acc.OwnerId != finalTargetId) {
        totalCambiosNecesarios++;
        String nombreFinal = userMap.containsKey(finalTargetId) ? userMap.get(finalTargetId).Name : 'Desconocido';
        System.debug('⚠️ CAMBIO DETECTADO: Cuenta: ' + acc.Name + 
                     ' | Dueño Actual: ' + acc.Owner.Name + 
                     ' | Nuevo Dueño: ' + nombreFinal + 
                     ' | Motivo: ' + motivo);
    }
}

System.debug('📈 --- RESUMEN EJECUTIVO ---');
System.debug('Total cuentas analizadas: ' + totalCuentasConVentas);
System.debug('Cuentas que requieren reasignación: ' + totalCambiosNecesarios);
System.debug('Cuentas que ya están correctas: ' + (totalCuentasConVentas - totalCambiosNecesarios));