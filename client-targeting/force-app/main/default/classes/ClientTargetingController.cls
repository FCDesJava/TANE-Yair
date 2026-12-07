/**
 * @description Controlador Senior para Client Targeting (V 4.0 - ESTABLE Y PLANA)
 * @author TANE Digital Architecture
 * ─────────────────────────────────────────────────────────────────────────────
 * FIX: Se eliminó el inner join de Opportunities (SELECT...FROM Opportunities) 
 * de la query dinámica principal. Esto erradica definitivamente el error 
 * "Nesting of semi join sub-selects is not supported" y permite combinar 
 * filtros de texto, inclusión, exclusión y actividad de manera simultánea.
 */
public inherited sharing class ClientTargetingController {

    private static final String PERMISO_VER_TODO        = 'Visualizacion_Global_Clienteling';
    private static final String PROFILE_SYS_ADMIN       = 'System Administrator';
    private static final String PROFILE_LIDERAZGO       = 'Liderazgo';
    private static final String FOLDER_EMAIL_RESTRICTED = '00lPK00000DYCAbYAP';

    // ══════════════════════════════════════════════════════════════════════════
    // GOVERNOR LIMIT SAFEGUARDS
    // ══════════════════════════════════════════════════════════════════════════
    private static final Integer GL_MAX_ACCOUNTS    = 1000;
    private static final Integer GL_MAX_OLI_SCAN    = 15000;
    private static final Integer GL_MAX_TASK_PRE    = 5000;
    private static final Integer GL_MAX_CATALOG     = 500;
    private static final Integer GL_MAX_USERS       = 500;
    private static final Integer GL_MAX_LIBRARIES   = 200;
    private static final Integer GL_MAX_TEMPLATES   = 200;
    private static final Integer GL_MAX_ASSETS      = 50;

    // ─────────────────────────────────────────────────────────────────────────
    // METADATA OPTIONS
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static Map<String, List<Map<String, String>>> getMetadataOptions() {
        try {
            Map<String, List<Map<String, String>>> options = new Map<String, List<Map<String, String>>>();

            User currentUser = [SELECT Id, Sucursal__c, Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
            Boolean isGlobal = FeatureManagement.checkPermission(PERMISO_VER_TODO) || currentUser.Profile.Name == PROFILE_SYS_ADMIN;

            List<Map<String, String>> boutiquesActivas = new List<Map<String, String>>();
            if (isGlobal) {
                boutiquesActivas.add(new Map<String, String>{ 'label' => '-- Todas las Boutiques --', 'value' => '' });
                for (AggregateResult ar : [
                    SELECT Sucursal__c FROM User
                    WHERE IsActive = true AND Sucursal__c != null
                    GROUP BY Sucursal__c ORDER BY Sucursal__c ASC
                    LIMIT :GL_MAX_CATALOG
                ]) {
                    String suc = (String) ar.get('Sucursal__c');
                    boutiquesActivas.add(new Map<String, String>{ 'label' => suc, 'value' => suc });
                }
            } else {
                String suc = String.isNotBlank(currentUser.Sucursal__c) ? currentUser.Sucursal__c : 'Sin Sucursal';
                boutiquesActivas.add(new Map<String, String>{ 'label' => suc, 'value' => suc });
            }
            options.put('boutiques', boutiquesActivas);

            options.put('segmentosSOB',   getUniqueValuesRaw('Account', 'Segmento_SOB__c'));
            options.put('nacionalidades', getUniqueValues('Account', 'Nacionalidad__c'));
            options.put('colecciones',    getUniqueValues('Product2', 'Coleccion__c'));
            options.put('categorias',     getUniqueValues('Product2', 'Categoria__c'));
            options.put('metales',        getUniqueValues('Product2', 'Metal__c'));
            options.put('fasesProducto',  getUniqueValues('Product2', 'Fase__c'));
            options.put('ejes',           getUniqueValues('Product2', 'Eje__c'));
            options.put('piedras',        getUniqueValues('Product2', 'Piedra__c'));

            options.put('engagementStatus', new List<Map<String, String>>{
                new Map<String, String>{ 'label' => '-- Todos --',    'value' => ''  },
                new Map<String, String>{ 'label' => 'Activo (1)',     'value' => '1' },
                new Map<String, String>{ 'label' => 'Inactivo (0)',   'value' => '0' }
            });

            List<Map<String, String>> plantillas = new List<Map<String, String>>{
                new Map<String, String>{ 'label' => '-- Selecciona Plantilla Oficial --', 'value' => '' }
            };
            Set<Id> folderIds = new Set<Id>{ FOLDER_EMAIL_RESTRICTED };
            for (Folder sf : [SELECT Id FROM Folder WHERE ParentId = :FOLDER_EMAIL_RESTRICTED LIMIT 50]) {
                folderIds.add(sf.Id);
            }
            for (EmailTemplate et : [
                SELECT Id, Name FROM EmailTemplate
                WHERE IsActive = true AND UiType = 'SFX' AND FolderId IN :folderIds
                ORDER BY Name ASC LIMIT :GL_MAX_TEMPLATES
            ]) {
                plantillas.add(new Map<String, String>{ 'label' => et.Name, 'value' => et.Id });
            }
            options.put('plantillasEmail', plantillas);

            options.put('meses', new List<Map<String, String>>{
                new Map<String, String>{ 'label' => 'Enero',      'value' => '1'  },
                new Map<String, String>{ 'label' => 'Febrero',    'value' => '2'  },
                new Map<String, String>{ 'label' => 'Marzo',      'value' => '3'  },
                new Map<String, String>{ 'label' => 'Abril',      'value' => '4'  },
                new Map<String, String>{ 'label' => 'Mayo',       'value' => '5'  },
                new Map<String, String>{ 'label' => 'Junio',      'value' => '6'  },
                new Map<String, String>{ 'label' => 'Julio',      'value' => '7'  },
                new Map<String, String>{ 'label' => 'Agosto',     'value' => '8'  },
                new Map<String, String>{ 'label' => 'Septiembre', 'value' => '9'  },
                new Map<String, String>{ 'label' => 'Octubre',    'value' => '10' },
                new Map<String, String>{ 'label' => 'Noviembre',  'value' => '11' },
                new Map<String, String>{ 'label' => 'Diciembre',  'value' => '12' }
            });

            return options;
        } catch (Exception e) {
            throw new AuraHandledException('Fallo carga metadatos: ' + e.getMessage());
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // VENDEDORES POR SUCURSAL
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getVendedoresBySucursal(String boutique) {
        List<Map<String, String>> vendedores = new List<Map<String, String>>{
            new Map<String, String>{ 'label' => '-- Todos los Asesores --', 'value' => '' }
        };
        String safeBoutique = String.isNotBlank(boutique) ? String.escapeSingleQuotes(boutique) : '';
        String query = 'SELECT Name FROM User WHERE IsActive = true';
        if (String.isNotBlank(safeBoutique)) { query += ' AND Sucursal__c = :safeBoutique'; }
        query += ' ORDER BY Name ASC LIMIT ' + GL_MAX_USERS;
        for (User u : Database.query(query)) {
            vendedores.add(new Map<String, String>{ 'label' => u.Name, 'value' => u.Name });
        }
        return vendedores;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // WHATSAPP LIBRARIES
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> getWhatsAppLibraries() {
        List<Map<String, String>> libs = new List<Map<String, String>>();
        libs.add(new Map<String, String>{ 'label' => '-- Selecciona una Biblioteca --', 'value' => '' });
        for (ContentWorkspace cw : [SELECT Id, Name FROM ContentWorkspace ORDER BY Name ASC LIMIT :GL_MAX_LIBRARIES]) {
            libs.add(new Map<String, String>{ 'label' => cw.Name, 'value' => cw.Id });
        }
        return libs;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // WHATSAPP ASSETS SEARCH (OPTIMIZADO Y SEGURO)
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled(cacheable=true)
    public static List<Map<String, String>> searchWhatsAppAssets(String libraryId, String keyword) {
        List<Map<String, String>> assets = new List<Map<String, String>>();
        try {
            // Protección de Governor Limits: Evitar escaneos masivos si no hay filtros
            if (String.isBlank(libraryId) && String.isBlank(keyword)) {
                return assets;
            }

            Set<Id> documentIds = new Set<Id>();
            
            if (String.isNotBlank(libraryId)) {
                for (ContentWorkspaceDoc cwd : [
                    SELECT ContentDocumentId FROM ContentWorkspaceDoc
                    WHERE ContentWorkspaceId = :libraryId LIMIT 5000
                ]) {
                    documentIds.add(cwd.ContentDocumentId);
                }
                // Si la librería existe pero está vacía, retornamos de inmediato
                if (documentIds.isEmpty()) return assets;
            }

            String searchStr = String.isNotBlank(keyword) ? '%' + String.escapeSingleQuotes(keyword) + '%' : '';
            String query = 'SELECT Id, Title, FileExtension, ContentDocumentId FROM ContentVersion WHERE IsLatest = true';
            
            if (!documentIds.isEmpty()) { 
                query += ' AND ContentDocumentId IN :documentIds'; 
            }
            if (String.isNotBlank(searchStr)) {
                query += ' AND Title LIKE :searchStr';
            }
            
            query += ' ORDER BY Title ASC LIMIT ' + GL_MAX_ASSETS;
            
            for (ContentVersion cv : Database.query(query)) {
                assets.add(new Map<String, String>{
                    'label' => cv.Title + '.' + cv.FileExtension,
                    'value' => cv.ContentDocumentId,
                    'url'   => '/sfc/servlet.shepherd/version/download/' + cv.Id
                });
            }
        } catch (Exception e) { 
            System.debug('Error buscando Assets: ' + e.getMessage()); 
            throw new AuraHandledException('Error técnico al cargar los recursos de WhatsApp. Por favor, contacte a soporte.');
        }
        return assets;
    }
    

    // ─────────────────────────────────────────────────────────────────────────
    // SEGMENTACIÓN PRINCIPAL
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled
    public static List<AccountWrapper> segmentClients(Map<String, Object> filters) {
        try {
            if (filters == null) return new List<AccountWrapper>();
            Set<Id> inclusionIds  = null;
            Set<Id> exclusionIds  = new Set<Id>();

            if (hasBehaviorFilters(filters, 'has')) {
                inclusionIds = getFilteredIds(filters, 'has');
                if (inclusionIds.isEmpty()) return new List<AccountWrapper>();
            }
            if (hasBehaviorFilters(filters, 'not')) {
                exclusionIds = getFilteredIds(filters, 'not');
            }
            return queryFinalAccounts(inclusionIds, exclusionIds, filters);
        } catch (Exception e) {
            throw new AuraHandledException('Error segmentación: ' + e.getMessage());
        }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // HELPER: Extracción de listas desde el mapa de filtros
    // ─────────────────────────────────────────────────────────────────────────
    private static List<String> extractList(Map<String, Object> f, String key) {
        List<String> res = new List<String>();
        if (!f.containsKey(key) || f.get(key) == null) return res;
        
        Object val = f.get(key);
        if (val instanceof List<Object>) {
            for (Object obj : (List<Object>)val) { 
                String strVal = String.valueOf(obj);
                if (String.isNotBlank(strVal)) {
                    res.add(strVal); 
                }
            }
        } else if (val instanceof String && String.isNotBlank((String)val)) {
            res.add((String)val);
        }
        return res;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // PRE-QUERIES PRODUCTOS
    // ─────────────────────────────────────────────────────────────────────────
    private static Set<Id> getFilteredIds(Map<String, Object> f, String prefix) {
        String query = 'SELECT Opportunity.AccountId FROM OpportunityLineItem ' +
                       'WHERE Opportunity.IsWon = true AND Opportunity.AccountId != null AND Product2Id != null';

        Date sd = parseDate(f.get(prefix + 'Start'));
        Date ed = parseDate(f.get(prefix + 'End'));
        if (sd != null) query += ' AND Opportunity.CloseDate >= :sd';
        if (ed != null) query += ' AND Opportunity.CloseDate <= :ed';

        List<String> cols    = extractList(f, prefix + 'Col');
        List<String> cats    = extractList(f, prefix + 'Cat');
        List<String> mets    = extractList(f, prefix + 'Met');
        List<String> fases   = extractList(f, prefix + 'Fase');
        List<String> ejes    = extractList(f, prefix + 'Eje');
        List<String> piedras = extractList(f, prefix + 'Piedra');

        if (!cols.isEmpty())    query += ' AND Product2.Coleccion__c IN :cols';
        if (!cats.isEmpty())    query += ' AND Product2.Categoria__c IN :cats';
        if (!mets.isEmpty())    query += ' AND Product2.Metal__c IN :mets';
        if (!fases.isEmpty())   query += ' AND Product2.Fase__c IN :fases';
        if (!ejes.isEmpty())    query += ' AND Product2.Eje__c IN :ejes';
        if (!piedras.isEmpty()) query += ' AND Product2.Piedra__c IN :piedras';

        String prodName = (String) f.get(prefix + 'ProdName');
        String prodSku  = (String) f.get(prefix + 'ProdSku');
        
        String likeProdName = String.isNotBlank(prodName) ? '%' + String.escapeSingleQuotes(prodName) + '%' : '';
        String likeProdSku  = String.isNotBlank(prodSku)  ? '%' + String.escapeSingleQuotes(prodSku) + '%'  : '';

        if (String.isNotBlank(likeProdName)) {
            query += ' AND Product2.Name LIKE :likeProdName';
        }
        if (String.isNotBlank(likeProdSku)) {
            query += ' AND Product2.ProductCode LIKE :likeProdSku';
        }

        query += ' LIMIT ' + GL_MAX_OLI_SCAN;

        Set<Id> ids = new Set<Id>();
        for (OpportunityLineItem oli : Database.query(query)) {
            if (oli.Opportunity != null && oli.Opportunity.AccountId != null) {
                ids.add(oli.Opportunity.AccountId);
            }
        }
        return ids;

    }

    // ─────────────────────────────────────────────────────────────────────────
    // QUERY FINAL DE ACCOUNTS — CERO semi-joins en WHERE y SELECT (Aplanada)
    // ─────────────────────────────────────────────────────────────────────────
    private static List<AccountWrapper> queryFinalAccounts(
        Set<Id> inclusionIds, Set<Id> exclusionIds, Map<String, Object> f
    ) {
        User currentUser = [SELECT Id, Sucursal__c, Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
        Boolean isGlobal    = FeatureManagement.checkPermission(PERMISO_VER_TODO) || currentUser.Profile.Name == PROFILE_SYS_ADMIN;
        Boolean isLiderazgo = currentUser.Profile.Name == PROFILE_LIDERAZGO;

        String safeBq   = String.isNotBlank((String)f.get('boutique')) ? String.escapeSingleQuotes((String)f.get('boutique')) : '';
        String safeVend = String.isNotBlank((String)f.get('vendedor')) ? String.escapeSingleQuotes((String)f.get('vendedor')) : '';
        Set<Id> validUserIds = new Set<Id>();

        if (isGlobal) {
            if (String.isNotBlank(safeBq) || String.isNotBlank(safeVend)) {
                String uq = 'SELECT Id FROM User WHERE IsActive = true';
                if (String.isNotBlank(safeBq))   uq += ' AND Sucursal__c = :safeBq';
                if (String.isNotBlank(safeVend))  uq += ' AND Name = :safeVend';
                uq += ' LIMIT ' + GL_MAX_USERS;
                validUserIds = new Map<Id, User>((List<User>)Database.query(uq)).keySet();
            }
        } else if (isLiderazgo) {
            String safeSucursal = String.escapeSingleQuotes(currentUser.Sucursal__c);
            String uq = 'SELECT Id FROM User WHERE IsActive = true AND Sucursal__c = :safeSucursal';
            if (String.isNotBlank(safeVend)) uq += ' AND Name = :safeVend';
            uq += ' LIMIT ' + GL_MAX_USERS;
            validUserIds = new Map<Id, User>((List<User>)Database.query(uq)).keySet();
        } else {
            validUserIds.add(currentUser.Id);
        }

        String lastContactMonths = (String) f.get('lastContactMonths');
        String actStartStr       = (String) f.get('activityStartDate');
        String actEndStr         = (String) f.get('activityEndDate');
        String activityMode      = (String) f.get('activityMode');

//
/*
Set<Id> accountsWithRecentTask = new Set<Id>();
        if (String.isNotBlank(lastContactMonths)) {
            Integer monthsBack = Integer.valueOf(lastContactMonths);
            Date    cutoffDate = Date.today().addMonths(-monthsBack);
            
            // FIX: Eliminado el GROUP BY. Un query normal soporta queryMore() hasta GL_MAX_TASK_PRE
            // El Set<Id> se encarga de mantener la unicidad de los AccountIds.
            for (Task t : [
                SELECT AccountId FROM Task
                WHERE AccountId != null AND ActivityDate >= :cutoffDate
                LIMIT :GL_MAX_TASK_PRE
            ]) {
                accountsWithRecentTask.add(t.AccountId);
            }
        }
*/
        Set<Id>  accountsInActivityRange    = new Set<Id>();
        Boolean  activityRangeFilterActive  = String.isNotBlank(actStartStr) || String.isNotBlank(actEndStr);
        Boolean  activityIsExclusion        = String.isNotBlank(activityMode) && activityMode.equalsIgnoreCase('exclusion');

        if (activityRangeFilterActive) {
            Date actStart = parseDate(actStartStr);
            Date actEnd   = parseDate(actEndStr);
            
            String taskPreQ = 'SELECT AccountId FROM Task WHERE AccountId != null';
            if (actStart != null) taskPreQ += ' AND ActivityDate >= :actStart';
            if (actEnd   != null) taskPreQ += ' AND ActivityDate <= :actEnd';
            taskPreQ += ' LIMIT ' + GL_MAX_TASK_PRE;
            
            // FIX: Eliminado el GROUP BY.
            for (Task t : Database.query(taskPreQ)) {
                accountsInActivityRange.add(t.AccountId);
            }
        }

        // 🛑 APLANAMIENTO: Se quitó el (SELECT Amount, CloseDate FROM Opportunities...) de aquí.
        String query =
            'SELECT Id, Name, FirstName, LastName, PersonEmail, PersonContactId, Telefono_Cliente__pc, ' +
            'Acepta_ser_contactado__c, PersonHasOptedOutOfEmail, No_Contactar__c, Active_Engagement_Value__c, RFC__c, Cliente_en_VENTANE__c, ' +
            'Segmento_SOB__c, LastActivityDate, Owner.Sucursal__c, Owner.Alias, Owner.Name, Total_Won_Amount__c, Average_Ticket__c ' +
            'FROM Account WHERE IsPersonAccount = true AND Owner.IsActive = true';

        if (inclusionIds != null) {
            if (!exclusionIds.isEmpty()) inclusionIds.removeAll(exclusionIds);
            if (inclusionIds.isEmpty()) return new List<AccountWrapper>();
            query += ' AND Id IN :inclusionIds';
        } else if (!exclusionIds.isEmpty()) {
            query += ' AND Id NOT IN :exclusionIds';
        }

        if (!validUserIds.isEmpty()) { query += ' AND OwnerId IN :validUserIds'; }

        String nom          = (String) f.get('nombre');
        String ape          = (String) f.get('apellido');
        String gen          = (String) f.get('sexo');
        String mCumple      = (String) f.get('mesCumple');
        String emailSearch  = (String) f.get('emailSearch');
        String phoneSearch  = (String) f.get('phoneSearch');
        String rfcSearch    = (String) f.get('rfcSearch');
        String ventaneSearch = (String) f.get('ventaneSearch');

        String likeNom     = String.isNotBlank(nom)          ? '%' + String.escapeSingleQuotes(nom) + '%'          : '';
        String likeApe     = String.isNotBlank(ape)          ? '%' + String.escapeSingleQuotes(ape) + '%'          : '';
        String safeGen     = String.isNotBlank(gen)          ? String.escapeSingleQuotes(gen)                      : '';
        String likeEmail   = String.isNotBlank(emailSearch)  ? '%' + String.escapeSingleQuotes(emailSearch) + '%'  : '';
        String likePhone   = String.isNotBlank(phoneSearch)  ? '%' + String.escapeSingleQuotes(phoneSearch) + '%'  : '';
        String likeRfc     = String.isNotBlank(rfcSearch)    ? '%' + String.escapeSingleQuotes(rfcSearch) + '%'    : '';
        String likeVentane = String.isNotBlank(ventaneSearch) ? '%' + String.escapeSingleQuotes(ventaneSearch) + '%' : '';
        Integer m          = String.isNotBlank(mCumple)      ? Integer.valueOf(mCumple)                            : null;

        if (String.isNotBlank(likeNom))     query += ' AND FirstName LIKE :likeNom';
        if (String.isNotBlank(likeApe))     query += ' AND LastName LIKE :likeApe';
        if (String.isNotBlank(safeGen))     query += ' AND Sexo__c = :safeGen';
        if (m != null)                      query += ' AND CALENDAR_MONTH(Fecha_de_Cumpleanios__c) = :m';
        if (String.isNotBlank(likeEmail))   query += ' AND PersonEmail LIKE :likeEmail';
        if (String.isNotBlank(likePhone))   query += ' AND Telefono_Cliente__pc LIKE :likePhone';
        if (String.isNotBlank(likeRfc))     query += ' AND RFC__c LIKE :likeRfc';
        if (String.isNotBlank(likeVentane)) query += ' AND Cliente_en_VENTANE__c LIKE :likeVentane';

        List<String> sobList = extractList(f, 'sob');
        if (!sobList.isEmpty()) { query += ' AND Segmento_SOB__c IN :sobList'; }

        Boolean fAceptaContacto = f.containsKey('aceptaContacto') ? Boolean.valueOf(f.get('aceptaContacto')) : false;
        Boolean fNoContactar    = f.containsKey('noContactar')    ? Boolean.valueOf(f.get('noContactar'))    : false;
        Boolean fEmailValido    = f.containsKey('emailValido')    ? Boolean.valueOf(f.get('emailValido'))    : false;
        if (fAceptaContacto) query += ' AND Acepta_ser_contactado__c = true';
        if (fNoContactar)    query += ' AND No_Contactar__c = true';
        if (fEmailValido)    query += ' AND PersonHasOptedOutOfEmail = false AND PersonEmail != null';

        Object engagementVal = f.get('activeEngagementValue');

    if (engagementVal != null) {
        try {
        // Convertimos el valor a String primero para normalizar, luego a Decimal para asegurar el tipo numérico
            String strValue = String.valueOf(engagementVal);
            Decimal numValue = Decimal.valueOf(strValue);
        
        // Agregamos a la query SIN comillas simples, respetando el tipo numérico
            query += ' AND Active_Engagement_Value__c = ' + numValue;
        
        } catch (Exception e) {
        // Log de error técnico para auditoría
            System.debug('Error en la conversión de Active_Engagement_Value__c: ' + e.getMessage());
        // Aquí podrías decidir si lanzar una excepción personalizada o simplemente ignorar el filtro
        }
    }



        String  montoMinStr = (String) f.get('montoMin');
        String  montoYTDStr = (String) f.get('montoYTD');
        Decimal mMin = String.isNotBlank(montoMinStr) ? Decimal.valueOf(montoMinStr) : null;
        Decimal mYTD = String.isNotBlank(montoYTDStr) ? Decimal.valueOf(montoYTDStr) : null;
        if (mMin != null) query += ' AND Average_Ticket__c >= :mMin';
        if (mYTD != null) query += ' AND Importe_Transacciones_YTD__c >= :mYTD';

    Date cutoffContactDate = null;
        if (String.isNotBlank(lastContactMonths)) {
            Integer monthsBack = Integer.valueOf(lastContactMonths);
            cutoffContactDate = Date.today().addMonths(-monthsBack);
            
            // 🚀 STARK FIX: Filtramos cuentas sin actividad reciente, o que NUNCA han tenido actividad
            query += ' AND (LastActivityDate <= :cutoffContactDate OR LastActivityDate = NULL)';
        }
        if (activityRangeFilterActive) {
            if (!accountsInActivityRange.isEmpty()) {
                query += activityIsExclusion
                    ? ' AND Id NOT IN :accountsInActivityRange'
                    : ' AND Id IN :accountsInActivityRange';
            } else if (!activityIsExclusion) {
                return new List<AccountWrapper>();
            }
        }

        query += ' ORDER BY Name ASC LIMIT ' + GL_MAX_ACCOUNTS;

        // 🚀 EJECUCIÓN OPTIMIZADA: Conservamos el ordenamiento inicial y manual de Oportunidades.
        List<Account> accounts = Database.query(query);
        List<AccountWrapper> results = new List<AccountWrapper>();
        Map<Id, AccountWrapper> wrapperMap = new Map<Id, AccountWrapper>();
        
        for (Account acc : accounts) { 
            AccountWrapper aw = new AccountWrapper(acc);
            results.add(aw); // Conserva el ORDER BY Name ASC original
            wrapperMap.put(acc.Id, aw); 
        }

        // Mapeo seguro de la última oportunidad (sin romper los límites de Nesting)
        if (!wrapperMap.isEmpty()) {
            for (Opportunity opp : [
                SELECT AccountId, CloseDate 
                FROM Opportunity 
                WHERE AccountId IN :wrapperMap.keySet() AND IsWon = true 
                ORDER BY CloseDate DESC
            ]) {
                AccountWrapper aw = wrapperMap.get(opp.AccountId);
                // Si aún no tiene fecha, es la más reciente por el orden DESC
                if (aw.lastPurchaseDate == null) {
                    aw.lastPurchaseDate = opp.CloseDate;
                }
            }
        }

        return results;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // CAMPAIGN MEMBERS
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled
    public static void addMembersToCampaign(List<Id> contactIds, Id campaignId) {
        try {
            if (contactIds == null || contactIds.isEmpty() || campaignId == null)
                throw new AuraHandledException('Datos insuficientes.');
            List<CampaignMember> membersToInsert = new List<CampaignMember>();
            Set<Id> existingContacts = new Set<Id>();
            for (CampaignMember cm : [
                SELECT ContactId FROM CampaignMember
                WHERE CampaignId = :campaignId AND ContactId IN :contactIds
            ]) {
                existingContacts.add(cm.ContactId);
            }
            for (Id cid : contactIds) {
                if (!existingContacts.contains(cid)) {
                    membersToInsert.add(new CampaignMember(CampaignId = campaignId, ContactId = cid, Status = 'Sent'));
                }
            }
            if (!membersToInsert.isEmpty() && Schema.sObjectType.CampaignMember.isCreateable()) {
                Database.insert(membersToInsert, false);
            }
        } catch (Exception e) { throw new AuraHandledException('Error inyección campaña: ' + e.getMessage()); }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // EMAIL MASIVO
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled
    public static void enviarPlantillaMasiva(List<Id> contactIds, Id templateId) {
        try {
            if (contactIds == null || contactIds.isEmpty() || templateId == null)
                throw new AuraHandledException('Faltan contactos o plantilla.');
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            for (Id cid : contactIds) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTargetObjectId(cid);
                mail.setTemplateId(templateId);
                mail.setSaveAsActivity(true);
                emails.add(mail);
            }
            if (!emails.isEmpty()) { Messaging.sendEmail(emails); }
        } catch (Exception e) { throw new AuraHandledException('Error de envío masivo: ' + e.getMessage()); }
    }

    // ─────────────────────────────────────────────────────────────────────────
    // REGISTRO DE INTERACCIÓN CLIENTELING (COMPLETADO)
    // ─────────────────────────────────────────────────────────────────────────
    @AuraEnabled
    public static void registrarInteraccionClienteling(Id accountId, String tipoContacto) {
        try {
            if (accountId == null || String.isBlank(tipoContacto)) {
                throw new AuraHandledException('Datos insuficientes para el registro.');
            }

            Account acc = [SELECT Id, PersonContactId FROM Account WHERE Id = :accountId LIMIT 1];
            
            if (acc.PersonContactId == null) {
                throw new AuraHandledException('El cliente no tiene un Contacto asociado.');
            }

            if (!Schema.sObjectType.Task.isCreateable()) {
                throw new AuraHandledException('No tiene permisos para registrar interacciones.');
            }

            Task t = new Task(
                WhoId = acc.PersonContactId,
                Subject = 'Contacto Clienteling: ' + tipoContacto,
                Status = 'Completed',
                Priority = 'Normal',
                ActivityDate = Date.today(),
                Description = 'Interacción registrada vía Clienteling'
            );

            insert t;

        } catch (Exception e) {
            System.debug('Error registrando interacción: ' + e.getMessage());
            throw new AuraHandledException('Error en el registro: ' + e.getMessage());
        }
     }

    // ─────────────────────────────────────────────────────────────────────────
    // CATÁLOGOS PRIVADOS
    // ─────────────────────────────────────────────────────────────────────────
    private static List<Map<String, String>> getUniqueValues(String obj, String field) {
        List<Map<String, String>> entries = new List<Map<String, String>>{
            new Map<String, String>{ 'label' => '-- Todos --', 'value' => '' }
        };
        entries.addAll(getUniqueValuesRaw(obj, field));
        return entries;
    }

    private static List<Map<String, String>> getUniqueValuesRaw(String obj, String field) {
        List<Map<String, String>> entries = new List<Map<String, String>>();
        try {
            String q = 'SELECT ' + field + ' f FROM ' + obj +
                       ' WHERE ' + field + ' != null GROUP BY ' + field +
                       ' ORDER BY ' + field + ' ASC LIMIT ' + GL_MAX_CATALOG;
            for (AggregateResult ar : Database.query(q)) {
                entries.add(new Map<String, String>{ 'label' => String.valueOf(ar.get('f')), 'value' => String.valueOf(ar.get('f')) });
            }
        } catch (Exception e) { System.debug('Error en colectar catálogos: ' + e.getMessage()); }
        return entries;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // UTILIDADES
    // ─────────────────────────────────────────────────────────────────────────
    private static Date parseDate(Object d) {
        if (d == null || String.valueOf(d) == '') return null;
        try { return Date.valueOf(String.valueOf(d)); } catch (Exception e) { return null; }
    }

    private static Boolean hasBehaviorFilters(Map<String, Object> f, String prefix) {
        List<String> keys = new List<String>{ 'Start', 'End', 'Col', 'Cat', 'Met', 'ProdName', 'ProdSku', 'Fase', 'Eje', 'Piedra' };
        for (String k : keys) {
            Object val = f.get(prefix + k);
            if (val != null) {
                if (val instanceof List<Object>) {
                    if (!((List<Object>)val).isEmpty()) {
                        return true;
                    }
                } 
                else if (String.isNotBlank(String.valueOf(val))) {
                    return true;
                }
            }
        }
        return false;
    }

    // ─────────────────────────────────────────────────────────────────────────
    // ACCOUNT WRAPPER
    // ─────────────────────────────────────────────────────────────────────────
    public class AccountWrapper {
        @AuraEnabled public String  id, name, email, phone, sob, boutique, owner;
        @AuraEnabled public String  whatsappLink, whatsappLabel, profileUrl, contactabilityIcon;
        @AuraEnabled public Id      personContactId;
        @AuraEnabled public Decimal totalTransacciones = 0;
        @AuraEnabled public Date    lastPurchaseDate;
        @AuraEnabled public Date    lastActivityDate;

        public AccountWrapper(Account acc) {
            this.id               = acc.Id;
            this.name             = acc.Name;
            this.email            = acc.PersonEmail;
            this.personContactId  = acc.PersonContactId;
            this.phone            = acc.Telefono_Cliente__pc;
            this.sob              = acc.Segmento_SOB__c;
            this.owner            = acc.Owner.Name;
            this.lastActivityDate = acc.LastActivityDate;
            this.profileUrl       = '/' + acc.Id;
            this.totalTransacciones = acc.Total_Won_Amount__c != null ? acc.Total_Won_Amount__c : 0;
            this.contactabilityIcon = acc.Acepta_ser_contactado__c
                ? 'utility:check' : (acc.No_Contactar__c ? 'utility:close' : 'utility:help');
            this.boutique = String.isNotBlank(acc.Owner.Sucursal__c)
                ? acc.Owner.Sucursal__c
                : (String.isNotBlank(acc.Owner.Alias) ? acc.Owner.Alias : 'Sin Boutique');

            if (String.isNotBlank(this.phone)) {
                String cp = this.phone.replaceAll('[^0-9]', '');
                if (cp.length() == 10) cp = '52' + cp;
                if (cp.length() == 12) {
                    this.whatsappLink  = 'https://wa.me/' + cp;
                    this.whatsappLabel = this.phone;
                } else {
                    this.whatsappLink  = '';
                    this.whatsappLabel = 'Invalido';
                }
            } else {
                this.whatsappLink  = '';
                this.whatsappLabel = '';
            }
            
            // 🛑 El mapeo de lastPurchaseDate ya no se hace aquí. 
            // Se hace en el controlador principal para evitar el Nesting Error.
        }
    }
}