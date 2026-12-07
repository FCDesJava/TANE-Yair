global class AccountReassignmentBatch implements Database.Batchable<SObject>, Database.Stateful {

    public Boolean isDryRun = true; 
    
    // Usaremos el nombre para evitar errores de ID inválido
    private Set<String> excludedAccountNames = new Set<String>{
        'EXTRANJERO MOSTRADOR'
    };


    
    global Database.QueryLocator start(Database.BatchableContext BC) {
        return Database.getQueryLocator([
            SELECT Id, Name, OwnerId 
            FROM Account 
            WHERE Name NOT IN :excludedAccountNames
        ]);
    }

    global void execute(Database.BatchableContext BC, List<Account> scope) {
        Set<Id> accountIds = new Map<Id, Account>(scope).keySet();
        List<Account> accountsToUpdate = new List<Account>();
        
        // 1. Mapa de Afinidad por Transacciones (Opportunity Owner)
        Map<Id, Id> preferredSellerMap = new Map<Id, Id>();
        AggregateResult[] groupedResults = [
            SELECT AccountId, OwnerId, COUNT(Id) total
            FROM Opportunity 
            WHERE AccountId IN :accountIds
            GROUP BY AccountId, OwnerId
            ORDER BY AccountId, COUNT(Id) DESC
        ];

        for (AggregateResult ar : groupedResults) {
            Id accId = (Id)ar.get('AccountId');
            Id oppOwnerId = (Id)ar.get('OwnerId');
            if (!preferredSellerMap.containsKey(accId)) {
                preferredSellerMap.put(accId, oppOwnerId);
            }
        }

        // 2. Cargar datos de usuarios candidatos y Mapa de Líderes
        Set<Id> candidateIds = new Set<Id>(preferredSellerMap.values());
        Map<Id, User> userMap = new Map<Id, User>([
            SELECT Id, IsActive, Sucursal__c FROM User WHERE Id IN :candidateIds
        ]);
        
        Map<String, User> leaderMap = getLeadersMap();

        for (Account acc : scope) {
            Id currentOwnerId = acc.OwnerId;
            Id winnerOppOwnerId = preferredSellerMap.get(acc.Id);
            
            if (winnerOppOwnerId == null) continue;

            Id targetOwnerId;
            User candidate = userMap.get(winnerOppOwnerId);

            if (candidate != null) {
                if (candidate.IsActive) {
                    targetOwnerId = candidate.Id;
                } else {
                    // Fallback: Si el vendedor está inactivo, entra Gerente/Subgerente
                    User leader = leaderMap.get(candidate.Sucursal__c);
                    targetOwnerId = (leader != null) ? leader.Id : currentOwnerId;
                }
            }

            // Comparación de Identidad: ¿El dueño actual es distinto al dueño por transacciones?
            if (targetOwnerId != null && targetOwnerId != currentOwnerId) {
                acc.OwnerId = targetOwnerId;
                accountsToUpdate.add(acc);
                
                System.debug('>> [TANE LOG] Cuenta: ' + acc.Name + ' | Reasignando a: ' + targetOwnerId);
            }
        }

        if (!accountsToUpdate.isEmpty()) {
            if (!isDryRun) {
                Database.update(accountsToUpdate, false);
            } else {
                System.debug('>> [MODO PRUEBA] Cuentas que requieren cambio: ' + accountsToUpdate.size());
            }
        }
    }

    global void finish(Database.BatchableContext BC) {
        System.debug('>> [TANE] Proceso finalizado correctamente.');
    }

    private Map<String, User> getLeadersMap() {
        Map<String, User> m = new Map<String, User>();
        for (User u : [SELECT Id, Sucursal__c, UserRole.Name FROM User 
                       WHERE IsActive = true 
                       AND (Profile.Name LIKE '%Liderazgo%' 
                            OR UserRole.Name LIKE '%GERENTE%' 
                            OR UserRole.Name LIKE '%SUBGERENTE%')
                       ORDER BY UserRole.Name ASC]) {
            if (u.Sucursal__c != null) m.put(u.Sucursal__c, u);
        }
        return m;
    }
}