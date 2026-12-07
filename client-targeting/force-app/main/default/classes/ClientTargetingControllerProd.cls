/**
 * @description Controller Senior para TANE - Client Targeting (Estrategia Multicapa Completa)
 * Gestiona filtros de Estructura, Datos Personales (incl. Cumpleaños/Opt-in) y ADN de Producto extendido.
 * * Este controlador permite segmentaciones complejas cruzando el historial de ventas (ADN Producto)
 * con el perfil demográfico del cliente en Salesforce.
 * * Desarrollado para: TANE México
 */
public with sharing class ClientTargetingController {

    /**
     * @description Obtiene los catálogos dinámicos para llenar los combobox del LWC.
     * Implementa cacheable=true para optimizar el performance en el cliente.
     */
    @AuraEnabled(cacheable=true)
    public static Map<String, List<Map<String, String>>> getMetadataOptions() {
        Map<String, List<Map<String, String>>> options = new Map<String, List<Map<String, String>>>();
        
        // 1. Capa Estructura y Cuenta
        options.put('boutiques', getUniqueValues('User', 'Sucursal__c'));
        options.put('segmentosSOB', getUniqueValues('Account', 'Segmento_SOB__c'));
        options.put('nacionalidades', getUniqueValues('Account', 'Nacionalidad__c'));
        
        // 2. Capa Producto (ADN Completo de TANE)
        options.put('universos', getUniqueValues('Product2', 'Universo__c'));
        options.put('colecciones', getUniqueValues('Product2', 'Coleccion__c'));
        options.put('categorias', getUniqueValues('Product2', 'Categoria__c'));
        options.put('metales', getUniqueValues('Product2', 'Metal__c'));
        options.put('piedras', getUniqueValues('Product2', 'Piedra__c'));
        options.put('familias', getUniqueValues('Product2', 'Family'));
        options.put('ejes', getUniqueValues('Product2', 'Eje__c'));
        
        // 3. Meses para Cumpleaños (Construcción Estática para Control de UI)
        options.put('meses', new List<Map<String, String>>{
            new Map<String, String>{'label'=>'Enero','value'=>'1'}, 
            new Map<String, String>{'label'=>'Febrero','value'=>'2'},
            new Map<String, String>{'label'=>'Marzo','value'=>'3'}, 
            new Map<String, String>{'label'=>'Abril','value'=>'4'},
            new Map<String, String>{'label'=>'Mayo','value'=>'5'}, 
            new Map<String, String>{'label'=>'Junio','value'=>'6'},
            new Map<String, String>{'label'=>'Julio','value'=>'7'}, 
            new Map<String, String>{'label'=>'Agosto','value'=>'8'},
            new Map<String, String>{'label'=>'Septiembre','value'=>'9'}, 
            new Map<String, String>{'label'=>'Octubre','value'=>'10'},
            new Map<String, String>{'label'=>'Noviembre','value'=>'11'}, 
            new Map<String, String>{'label'=>'Diciembre','value'=>'12'}
        });

        return options;
    }

    /**
     * @description Filtra vendedores basados en la sucursal seleccionada dinámicamente.
     */
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getVendedoresBySucursal(String boutique) {
        List<Map<String, String>> vends = new List<Map<String, String>>{ 
            new Map<String, String>{'label'=>'-- Todos --','value'=>''} 
        };
        
        String query = 'SELECT Name FROM User WHERE IsActive = true';
        if(String.isNotBlank(boutique)) {
            query += ' AND Sucursal__c = :boutique';
        }
        query += ' ORDER BY Name ASC';
        
        for(User u : Database.query(query)) {
            vends.add(new Map<String, String>{'label'=>u.Name, 'value'=>u.Name});
        }
        return vends;
    }

    /**
     * @description Motor de segmentación principal que orquesta las capas de datos.
     */
    @AuraEnabled
    public static List<AccountWrapper> segmentClients(Map<String, Object> filters) {
        try {
            if (filters == null) return new List<AccountWrapper>();
            
            Set<Id> behaviorAccountIds = null; 
            Set<Id> exclusionIds = new Set<Id>(); 

            // Identificar presencia de filtros de comportamiento
            Boolean hasInc = hasBehaviorFilters(filters, 'has');
            Boolean hasExc = hasBehaviorFilters(filters, 'not');

            // 1. Capa de Inclusión: Clientes que compraron ciertos productos
            if (hasInc) {
                behaviorAccountIds = getFilteredIds(filters, 'has');
                if (behaviorAccountIds.isEmpty()) return new List<AccountWrapper>();
            }

            // 2. Capa de Exclusión: Clientes que NO deben aparecer por compras previas
            if (hasExc) {
                exclusionIds = getFilteredIds(filters, 'not');
            }

            // 3. Ejecución de la Query Final unificando Sets y Datos de Perfil
            return queryFinalAccounts(behaviorAccountIds, exclusionIds, filters);

        } catch (Exception e) {
            throw new AuraHandledException('Error en el motor de segmentación: ' + e.getMessage());
        }
    }

    /**
     * @description Lógica interna para filtrar IDs de cuentas mediante Opportunity y OpportunityLineItem.
     */
    private static Set<Id> getFilteredIds(Map<String, Object> f, String prefix) {
        String query = 'SELECT AccountId FROM Opportunity WHERE IsWon = true AND AccountId != null';
        
        // Filtros Temporales
        Date sd = parseDate(f.get(prefix + 'Start'));
        Date ed = parseDate(f.get(prefix + 'End'));
        if (sd != null) query += ' AND CloseDate >= :sd';
        if (ed != null) query += ' AND CloseDate <= :ed';

        // Extracción de parámetros de producto
        String pName = (String)f.get(prefix + 'ProdName');
        String sku = (String)f.get(prefix + 'Sku');
        String univ = (String)f.get(prefix + 'Univ');
        String col = (String)f.get(prefix + 'Col');
        String cat = (String)f.get(prefix + 'Cat');
        String met = (String)f.get(prefix + 'Met');
        String pie = (String)f.get(prefix + 'Pie');
        String fam = (String)f.get(prefix + 'Fam');
        String eje = (String)f.get(prefix + 'Eje');

        // Subquery optimizada para ADN de Producto
        query += ' AND Id IN (SELECT OpportunityId FROM OpportunityLineItem WHERE Product2Id != null';
        
        if (String.isNotBlank(pName)) {
            String search = '%' + pName + '%';
            query += ' AND Product2.Name LIKE :search';
        }
        if (String.isNotBlank(sku))  query += ' AND Product2.ProductCode = :sku';
        if (String.isNotBlank(univ)) query += ' AND Product2.Universo__c = :univ';
        if (String.isNotBlank(col))  query += ' AND Product2.Coleccion__c = :col';
        if (String.isNotBlank(cat))  query += ' AND Product2.Categoria__c = :cat';
        if (String.isNotBlank(met))  query += ' AND Product2.Metal__c = :met';
        if (String.isNotBlank(pie))  query += ' AND Product2.Piedra__c = :pie';
        if (String.isNotBlank(fam))  query += ' AND Product2.Family = :fam';
        if (String.isNotBlank(eje))  query += ' AND Product2.Eje__c = :eje';
        
        query += ')';

        Set<Id> ids = new Set<Id>();
        for (Opportunity o : Database.query(query)) {
            ids.add(o.AccountId);
        }
        return ids;
    }

    /**
     * @description Construcción de la consulta final sobre el objeto Account (PersonAccount).
     */
    private static List<AccountWrapper> queryFinalAccounts(Set<Id> inclusionIds, Set<Id> exclusionIds, Map<String, Object> f) {
        
        String query = 'SELECT Id, Name, FirstName, LastName, PersonEmail, Telefono_Cliente__pc, ' +
                       'Segmento_SOB__c, Owner.Sucursal__c, Owner.Name, Monto_total_de_Transacciones__c, ' +
                       '(SELECT Amount, CloseDate FROM Opportunities WHERE IsWon = true ORDER BY CloseDate DESC LIMIT 1) ' +
                       'FROM Account WHERE IsPersonAccount = true';

        // Lógica de Sets (Inclusión - Exclusión)
        if (inclusionIds != null) {
            if (!exclusionIds.isEmpty()) {
                inclusionIds.removeAll(exclusionIds);
            }
            if (inclusionIds.isEmpty()) return new List<AccountWrapper>();
            query += ' AND Id IN :inclusionIds';
        } else if (!exclusionIds.isEmpty()) {
            query += ' AND Id NOT IN :exclusionIds';
        }

        // --- CAPA 1: ESTRUCTURA Y ASIGNACIÓN ---
        String bq = (String)f.get('boutique');
        String vend = (String)f.get('vendedor');
        if (String.isNotBlank(bq))   query += ' AND Owner.Sucursal__c = :bq';
        if (String.isNotBlank(vend)) query += ' AND Owner.Name = :vend';

        // --- CAPA 2: DATOS DEMOGRÁFICOS Y PERFIL ---
        String nom = (String)f.get('nombre');
        String ape = (String)f.get('apellido');
        String sob = (String)f.get('sob');
        String gen = (String)f.get('sexo');
        String nac = (String)f.get('nacionalidad');
        String mCumple = (String)f.get('mesCumple');
        String acepta = (String)f.get('aceptaContactado');

        if (String.isNotBlank(nom)) {
            String n = nom + '%'; 
            query += ' AND FirstName LIKE :n';
        }
        if (String.isNotBlank(ape)) {
            String a = ape + '%'; 
            query += ' AND LastName LIKE :a';
        }
        if (String.isNotBlank(sob)) query += ' AND Segmento_SOB__c = :sob';
        if (String.isNotBlank(gen)) query += ' AND Sexo__c = :gen';
        if (String.isNotBlank(nac)) query += ' AND Nacionalidad__c = :nac';
        
        if (String.isNotBlank(acepta)) {
            Boolean bAcepta = Boolean.valueOf(acepta);
            query += ' AND Acepta_ser_contactado__c = :bAcepta';
        }

        if (String.isNotBlank(mCumple)) {
            Integer m = Integer.valueOf(mCumple);
            query += ' AND CALENDAR_MONTH(Fecha_de_Cumpleanios__c) = :m';
        }

        query += ' ORDER BY Name ASC LIMIT 1000';

        List<AccountWrapper> results = new List<AccountWrapper>();
        for (Account acc : Database.query(query)) {
            results.add(new AccountWrapper(acc));
        }
        return results;
    }

    /**
     * @description Helper para la obtención de valores únicos mediante Aggregate Queries.
     */
    private static List<Map<String, String>> getUniqueValues(String obj, String field) {
        List<Map<String, String>> entries = new List<Map<String, String>>{ 
            new Map<String, String>{'label'=>'-- Todos --','value'=>''} 
        };
        try {
            String q = 'SELECT ' + field + ' f FROM ' + obj + ' WHERE ' + field + ' != null GROUP BY ' + field + ' ORDER BY ' + field + ' ASC';
            for (AggregateResult ar : Database.query(q)) {
                String s = String.valueOf(ar.get('f'));
                entries.add(new Map<String, String>{'label'=>s, 'value'=>s});
            }
        } catch(Exception e) { 
            System.debug('Error en Metadata: ' + e.getMessage()); 
        }
        return entries;
    }

    private static Date parseDate(Object d) { 
        if (d == null || String.valueOf(d) == '') return null;
        try { return Date.valueOf(String.valueOf(d)); } catch(Exception e) { return null; }
    }

    private static Boolean hasBehaviorFilters(Map<String, Object> f, String prefix) {
        return f.get(prefix + 'Start') != null || f.get(prefix + 'End') != null || 
               String.isNotBlank((String)f.get(prefix + 'ProdName')) || 
               String.isNotBlank((String)f.get(prefix + 'Sku')) ||
               String.isNotBlank((String)f.get(prefix + 'Univ')) ||
               String.isNotBlank((String)f.get(prefix + 'Col')) ||
               String.isNotBlank((String)f.get(prefix + 'Cat')) ||
               String.isNotBlank((String)f.get(prefix + 'Met')) ||
               String.isNotBlank((String)f.get(prefix + 'Pie')) ||
               String.isNotBlank((String)f.get(prefix + 'Fam')) ||
               String.isNotBlank((String)f.get(prefix + 'Eje'));
    }

    /**
     * @description Clase Wrapper para la normalización de datos hacia el LWC.
     */
    public class AccountWrapper {
        @AuraEnabled public String id, name, email, phone, sob, boutique, owner, whatsappLink, whatsappLabel;
        @AuraEnabled public Decimal totalTransacciones = 0;
        @AuraEnabled public Date lastPurchaseDate;

        public AccountWrapper(Account acc) {
            this.id = acc.Id;
            this.name = acc.Name;
            this.email = acc.PersonEmail;
            this.phone = acc.Telefono_Cliente__pc;
            this.sob = acc.Segmento_SOB__c;
            this.boutique = acc.Owner.Sucursal__c;
            this.owner = acc.Owner.Name;
            this.totalTransacciones = acc.Monto_total_de_Transacciones__c != null ? acc.Monto_total_de_Transacciones__c : 0;
            
            // Lógica de Normalización de WhatsApp
            if (String.isNotBlank(this.phone)) {
                String cleanPhone = this.phone.replaceAll('[^0-9]', '');
                if(cleanPhone.length() == 10) cleanPhone = '52' + cleanPhone;
                
                if(cleanPhone.length() == 12) {
                    this.whatsappLink = 'https://wa.me/' + cleanPhone;
                    this.whatsappLabel = this.phone;
                } else {
                    this.whatsappLink = '#';
                    this.whatsappLabel = 'INVÁLIDO (' + this.phone + ')';
                }
            } else {
                this.whatsappLink = '#';
                this.whatsappLabel = 'SIN TELÉFONO';
            }

            if (acc.Opportunities != null && !acc.Opportunities.isEmpty()) {
                this.lastPurchaseDate = acc.Opportunities[0].CloseDate;
            }
        }
    }
}
