/**
 * @description       : Batch para segmentar Clientes (Cuentas) basado en la regla de Pareto (80/20),
 * marcar 'NUEVO' a clientes con compras en 2026, y asignar 'INACTIVO' a clientes sin compras
 * en ningún periodo. (Regla de exclusión por Owner eliminada).
 * @author            : Tony Stark (IA)
 **/
global class SOBSegmentationBatch implements Database.Batchable<SObject>, Database.Stateful {
 
    global Decimal totalVentaRetailGlobal = 0;
    global Decimal montoAcumuladoCorriente = 0;
    
    // Lista de Asesores Preferidos que fuerzan el segmento a 'Ventas Corporativas'
    global Set<Id> excludedAdvisorIds = new Set<Id>();
    global static final String SUCURSAL_VENTAS_CORPORATIVAS = 'Ventas Corporativas';
    global static final String SEGMENTO_VENTAS_CORPORATIVAS = 'Ventas Corporativas';
 
    /**
     * @description : Constructor. Se ejecuta al instanciar el Batch para pre-cargar datos estáticos.
     */
    global SOBSegmentationBatch() {
        // Recolectar Ids de asesores cuya cartera es Ventas Corporativas
        for (User u : [
            SELECT Id FROM User
            WHERE Name IN ('Sofia Calderon', 'Grecia Guerrero', 'Erick Quiroz','Emilia Gil')
        ]) {
            excludedAdvisorIds.add(u.Id);
        }
    }
 
    /**
     * @description : Start. Define el universo de cuentas a procesar ordenadas para Pareto.
     */
    global Database.QueryLocator start(Database.BatchableContext bc) {
        // 1. Calcular el denominador usando el Custom Setting para evitar el límite "Too many query rows: 50001"
        Agregado_SOB__c agregado = Agregado_SOB__c.getOrgDefaults();
        
        Decimal sumaElegible = (agregado != null) ? agregado.Total_Venta__c : 0;
        
        totalVentaRetailGlobal = (sumaElegible != null && sumaElegible > 0)
            ? sumaElegibletane or
            : 1; // Evitar la destructiva excepción "Divide by Zero"
 
        // 2. Traer todas las cuentas ordenadas de MAYOR a MENOR monto (2023-2025).
        // NULLS LAST asegura que las cuentas con monto 0 o nulo queden al final de la iteración.
        return Database.getQueryLocator([
            SELECT Id, Monto_Transacciones_2023_2025__c, Total_de_Ventas_2026__c, Segmento_SOB__c,
                   OwnerId, Asesor_Preferido__c, Sucursal_Preferida__c
            FROM Account
            ORDER BY Monto_Transacciones_2023_2025__c DESC NULLS LAST
        ]);
    }
 
    /**
     * @description : Execute. Evalúa cada chunk de registros de manera secuencial (Stateful).
     */
    global void execute(Database.BatchableContext bc, List<Account> scope) {
        List<Account> updates = new List<Account>();
 
        // Es vital usar bypass para no disparar reglas de negocio innecesarias ni flujos pesados.
        // Lo envolvemos en un try-finally para asegurar que siempre se reactive.
        TriggerBypass.bypassAccount = true;
 
        try {
            for (Account acc : scope) {
                String nuevoSegmento = '';
                Decimal monto23_25 = acc.Monto_Transacciones_2023_2025__c != null ? acc.Monto_Transacciones_2023_2025__c : 0;
                Decimal compras2026 = acc.Total_de_Ventas_2026__c != null ? acc.Total_de_Ventas_2026__c : 0;
                
                Boolean esVentasCorporativas = excludedAdvisorIds.contains(acc.Asesor_Preferido__c)
                    || SUCURSAL_VENTAS_CORPORATIVAS.equalsIgnoreCase(acc.Sucursal_Preferida__c);
 
                // REGLA 1: Asesor Preferido es de la cartera de Ventas Corporativas, o la
                // Sucursal Preferida es 'Ventas Corporativas' -> segmento fijo, fuera de Pareto.
                // Tiene precedencia sobre INACTIVO/NUEVO/Pareto.
                if (esVentasCorporativas) {
                    nuevoSegmento = SEGMENTO_VENTAS_CORPORATIVAS;
                }
                // REGLA 2: Sin ventas en NINGÚN periodo (2023-2025 y 2026 en 0) -> INACTIVO
                else if (monto23_25 == 0 && compras2026 == 0) {
                    nuevoSegmento = 'INACTIVO';
                }
                // REGLA 3: Con compras en 2026 -> NUEVO (tiene precedencia sobre el Pareto)
                else if (monto23_25 == 0 && compras2026 > 0) {
                    nuevoSegmento = 'NUEVO';
                }
                // REGLA 4: Cliente con transacciones en 2023-2025 (Regla de Pareto Dinámica)
                else {
                    montoAcumuladoCorriente += monto23_25;
                    Decimal porcentajePareto = montoAcumuladoCorriente / totalVentaRetailGlobal;
 
                    if (porcentajePareto <= 0.10) {
                        nuevoSegmento = 'TOP';
                    } else if (porcentajePareto <= 0.25) {
                        nuevoSegmento = 'HIGH POTENTIAL';
                    } else if (porcentajePareto <= 0.45) {
                        nuevoSegmento = 'POTENTIAL';
                    } else if (porcentajePareto <= 0.85) {
                        nuevoSegmento = 'GOOD CLIENT';
                    } else {
                        nuevoSegmento = 'NORMAL CLIENT';
                    }
                }
 
                // Validar si el segmento realmente cambió para ahorrar operaciones DML (Governor Limits)
                if (acc.Segmento_SOB__c != nuevoSegmento) {
                    acc.Segmento_SOB__c = nuevoSegmento;
                    updates.add(acc);
                }
            }
 
            // DML update masivo y seguro, permitiendo fallos parciales
            if (!updates.isEmpty()) {
                Database.update(updates, false);
            }
        } finally {
            // Siempre devolver el bypass a false para no corromper otras automatizaciones
            TriggerBypass.bypassAccount = false;
        }
    }
 
    /**
     * @description : Finish. Ejecutado al terminar de procesar todos los chunks.
     */
    global void finish(Database.BatchableContext bc) {
        System.debug('✅ Segmentación SOB finalizada con éxito. Monto Acumulado Corriente: ' + montoAcumuladoCorriente);
    }
}