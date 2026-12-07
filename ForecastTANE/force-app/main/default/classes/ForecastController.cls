public with sharing class ForecastController {
    
    @AuraEnabled(cacheable=true)
    public static Map<String, Object> getEphPolancoData() {
        return new Map<String, Object>{
            'BOUTIQUE' => 'EPH- POLANCO',
            'BUDGET' => 2500000,
            'FORECAST' => 1950000,
            'VENTA_REAL_TOTAL' => 950000,
            'EJES' => new Map<String, Decimal>{
                'PLATA' => 300000,
                'PLATA_CON_OTROS' => 400000,
                'DIAMANTES' => 200000,
                'ORO' => 50000
            }
        };
    }

    @AuraEnabled
    public static void guardarCierreEPH(String payloadJson) {
        try {
            if (String.isBlank(payloadJson)) {
                throw new AuraHandledException('El contenido del cierre no puede estar vacío.');
            }
            System.debug('Guardando cierre EPH- POLANCO: ' + payloadJson);
        } catch (Exception e) {
            throw new AuraHandledException('Error al guardar el registro: ' + e.getMessage());
        }
    }
}