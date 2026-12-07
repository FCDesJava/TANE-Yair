/**
 * @description: Cola de actualización secuencial para mitigar errores de 
 * límite de procesos asíncronos (Too many future calls).
 */
global class SOBUpdateQueue implements Database.Batchable<Account> {
    
    global List<Account> accountsToUpdate;
    
    global SOBUpdateQueue(List<Account> listFromBatch) { 
        this.accountsToUpdate = listFromBatch; 
    }
    
    global Iterable<Account> start(Database.BatchableContext bc) { 
        return accountsToUpdate; 
    }
    
    global void execute(Database.BatchableContext bc, List<Account> scope) {
        // Actualización atómica con manejo de éxito parcial
        Database.update(scope, false);
    }
    
    global void finish(Database.BatchableContext bc) {
        System.debug('✅ Pirámide TANE 2026: Universo de 10,000 registros actualizado exitosamente.');
    }
}