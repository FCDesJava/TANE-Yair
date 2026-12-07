/**
 * @description Controlador Senior para TANE - Client Targeting (Estrategia Multicapa Completa)
 * Solución: Sincronización total de variables de estado, ADN completo e inyección limpia de SOQL.
 */
public with sharing class ClientTargetingController {

  private static final String PERMISO_VER_TODO = 'Visualizacion_Global_Clienteling';
  private static final String PROFILE_SYS_ADMIN = 'System Administrator'; 
  
  @AuraEnabled(cacheable=true)
  public static Map<String, List<Map<String, String>>> getMetadataOptions() {
    try {
      Map<String, List<Map<String, String>>> options = new Map<String, List<Map<String, String>>>();

      User currentUser = [SELECT Id, Sucursal__c, Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
      Boolean tienePermisoGlobal = FeatureManagement.checkPermission(PERMISO_VER_TODO) || currentUser.Profile.Name == PROFILE_SYS_ADMIN;

      List<Map<String, String>> boutiquesActivas = new List<Map<String, String>>();
      if (tienePermisoGlobal) {
          boutiquesActivas.add(new Map<String, String>{ 'label' => '-- Todas las Boutiques --', 'value' => '' });
          for (AggregateResult ar : [SELECT Sucursal__c FROM User WHERE IsActive = true AND Sucursal__c != null GROUP BY Sucursal__c ORDER BY Sucursal__c ASC]) {
            String suc = (String) ar.get('Sucursal__c');
            boutiquesActivas.add(new Map<String, String>{ 'label' => suc, 'value' => suc });
          }
      } else {
          String sucursalAsesor = String.isNotBlank(currentUser.Sucursal__c) ? currentUser.Sucursal__c : 'Sin Sucursal';
          boutiquesActivas.add(new Map<String, String>{ 'label' => sucursalAsesor, 'value' => sucursalAsesor });
      }
      options.put('boutiques', boutiquesActivas);

      options.put('tiposActividad', new List<Map<String, String>>{
        new Map<String, String>{ 'label' => '-- Cualquier Actividad --', 'value' => '' },
        new Map<String, String>{ 'label' => 'Llamada (Call)', 'value' => 'Call' },
        new Map<String, String>{ 'label' => 'Correo (Email)', 'value' => 'Email' },
        new Map<String, String>{ 'label' => 'WhatsApp / Mensajería', 'value' => 'WhatsApp' }
      });

      // Mapeo Completo de Atributos de Producto para evitar selectores vacíos
      options.put('segmentosSOB', getUniqueValues('Account', 'Segmento_SOB__c'));
      options.put('nacionalidades', getUniqueValues('Account', 'Nacionalidad__c'));
      options.put('universos', getUniqueValues('Product2', 'Universo__c'));
      options.put('colecciones', getUniqueValues('Product2', 'Coleccion__c'));
      options.put('categorias', getUniqueValues('Product2', 'Categoria__c'));
      options.put('metales', getUniqueValues('Product2', 'Metal__c'));
      options.put('fasesProducto', getUniqueValues('Product2', 'Fase__c'));
      options.put('piedras', getUniqueValues('Product2', 'Piedra__c'));
      options.put('familias', getUniqueValues('Product2', 'Familia__c'));
      options.put('ejes', getUniqueValues('Product2', 'Eje__c'));

      List<Map<String, String>> plantillas = new List<Map<String, String>>{
          new Map<String, String>{ 'label' => '-- Selecciona Plantilla Oficial Tane --', 'value' => '' }
      };
      for(EmailTemplate et : [SELECT Id, Name FROM EmailTemplate WHERE IsActive = true ORDER BY Name ASC LIMIT 50]) {
          plantillas.add(new Map<String, String>{ 'label' => et.Name, 'value' => et.Id });
      }
      options.put('plantillasEmail', plantillas);

      options.put('meses', new List<Map<String, String>>{
          new Map<String, String>{ 'label' => 'Enero', 'value' => '1' }, new Map<String, String>{ 'label' => 'Febrero', 'value' => '2' },
          new Map<String, String>{ 'label' => 'Marzo', 'value' => '3' }, new Map<String, String>{ 'label' => 'Abril', 'value' => '4' },
          new Map<String, String>{ 'label' => 'Mayo', 'value' => '5' }, new Map<String, String>{ 'label' => 'Junio', 'value' => '6' },
          new Map<String, String>{ 'label' => 'Julio', 'value' => '7' }, new Map<String, String>{ 'label' => 'Agosto', 'value' => '8' },
          new Map<String, String>{ 'label' => 'Septiembre', 'value' => '9' }, new Map<String, String>{ 'label' => 'Octubre', 'value' => '10' },
          new Map<String, String>{ 'label' => 'Noviembre', 'value' => '11' }, new Map<String, String>{ 'label' => 'Diciembre', 'value' => '12' }
      });

      return options;
    } catch (Exception e) { throw new AuraHandledException('Fallo carga metadatos: ' + e.getMessage()); }
  }

  @AuraEnabled(cacheable=true)
  public static List<Map<String, String>> getVendedoresBySucursal(String boutique) {
    List<Map<String, String>> vendedores = new List<Map<String, String>>{ new Map<String, String>{ 'label' => '-- Todos los Asesores --', 'value' => '' } };
    String query = 'SELECT Name FROM User WHERE IsActive = true';
    if (String.isNotBlank(boutique)) { String safeBoutique = String.escapeSingleQuotes(boutique); query += ' AND Sucursal__c = :safeBoutique'; }
    query += ' ORDER BY Name ASC';
    for (User u : Database.query(query)) { vendedores.add(new Map<String, String>{ 'label' => u.Name, 'value' => u.Name }); }
    return vendedores;
  }

  @AuraEnabled
  public static List<AccountWrapper> segmentClients(Map<String, Object> filters) {
    try {
      if (filters == null) return new List<AccountWrapper>();
      Set<Id> behaviorAccountIds = null;
      Set<Id> exclusionIds = new Set<Id>();

      if (hasBehaviorFilters(filters, 'has')) {
        behaviorAccountIds = getFilteredIds(filters, 'has');
        if (behaviorAccountIds.isEmpty()) return new List<AccountWrapper>();
      }

      if (hasBehaviorFilters(filters, 'not')) { exclusionIds = getFilteredIds(filters, 'not'); }

      return queryFinalAccounts(behaviorAccountIds, exclusionIds, filters);
    } catch (Exception e) { throw new AuraHandledException('Error segmentación: ' + e.getMessage()); }
  }

  @AuraEnabled
  public static void addMembersToCampaign(List<Id> contactIds, Id campaignId) {
      try {
          if (contactIds == null || contactIds.isEmpty() || campaignId == null) throw new AuraHandledException('Datos insuficientes.');
          List<CampaignMember> membersToInsert = new List<CampaignMember>();
          Set<Id> existingContacts = new Set<Id>();
          for (CampaignMember cm : [SELECT ContactId FROM CampaignMember WHERE CampaignId = :campaignId AND ContactId IN :contactIds]) { existingContacts.add(cm.ContactId); }
          for (Id cid : contactIds) {
              if (!existingContacts.contains(cid)) { membersToInsert.add(new CampaignMember(CampaignId = campaignId, ContactId = cid, Status = 'Sent')); }
          }
          if (!membersToInsert.isEmpty() && Schema.sObjectType.CampaignMember.isCreateable()) { Database.insert(membersToInsert, false); }
      } catch (Exception e) { throw new AuraHandledException('Error inyección campaña: ' + e.getMessage()); }
  }

  @AuraEnabled
  public static void enviarPlantillaMasiva(List<Id> contactIds, Id templateId) {
      try {
          if (contactIds == null || contactIds.isEmpty() || templateId == null) throw new AuraHandledException('Faltan contactos o plantilla.');
          List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
          for (Id cid : contactIds) {
              Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
              mail.setTargetObjectId(cid);
              mail.setTemplateId(templateId);
              mail.setSaveAsActivity(true);
              emails.add(mail);
          }
          if(!emails.isEmpty()) { Messaging.sendEmail(emails); }
      } catch (Exception e) { throw new AuraHandledException('Error de envío masivo: ' + e.getMessage()); }
  }

  @AuraEnabled
  public static void registrarInteraccionClienteling(Id accountId, String tipoContacto) {
      try {
          if (accountId == null || String.isBlank(tipoContacto)) return;
          Account acc = [SELECT PersonContactId, Name FROM Account WHERE Id = :accountId LIMIT 1];
          Task t = new Task();
          t.Subject = 'Clienteling TANE: Contacto vía ' + tipoContacto;
          t.WhatId = accountId;
          if (acc.PersonContactId != null) { t.WhoId = acc.PersonContactId; }
          t.Status = 'Completed'; t.Priority = 'Normal'; t.ActivityDate = Date.today();
          t.Description = 'Interacción inteligente iniciada desde el hipersegmentador de Clienteling.';
          if (Schema.sObjectType.Task.isCreateable()) { insert t; }
      } catch (Exception e) { System.debug('Error mitigado en registro de actividad: ' + e.getMessage()); }
  }

  private static List<Map<String, String>> getUniqueValues(String obj, String field) {
    List<Map<String, String>> entries = new List<Map<String, String>>{ new Map<String, String>{ 'label' => '-- Todos --', 'value' => '' } };
    try {
      DescribeSObjectResult objDescribe = Schema.getGlobalDescribe().get(obj).getDescribe();
      if (!objDescribe.isAccessible() || !objDescribe.fields.getMap().get(field).getDescribe().isAccessible()) return entries;
      String q = 'SELECT ' + String.escapeSingleQuotes(field) + ' f FROM ' + String.escapeSingleQuotes(obj) + ' WHERE ' + String.escapeSingleQuotes(field) + ' != null GROUP BY ' + String.escapeSingleQuotes(field) + ' ORDER BY ' + String.escapeSingleQuotes(field) + ' ASC';
      for (AggregateResult ar : Database.query(q)) { String s = String.valueOf(ar.get('f')); entries.add(new Map<String, String>{ 'label' => s, 'value' => s }); }
    } catch (Exception e) { System.debug('Error en colectar catálogos: ' + e.getMessage()); }
    return entries;
  }

  private static Set<Id> getFilteredIds(Map<String, Object> f, String prefix) {
    String query = 'SELECT AccountId FROM Opportunity WHERE IsWon = true AND AccountId != null';
    Date sd = parseDate(f.get(prefix + 'Start'));
    Date ed = parseDate(f.get(prefix + 'End'));
    if (sd != null) query += ' AND CloseDate >= :sd';
    if (ed != null) query += ' AND CloseDate <= :ed';

    String univ = (String) f.get(prefix + 'Univ');
    String col = (String) f.get(prefix + 'Col');
    String cat = (String) f.get(prefix + 'Cat');
    String met = (String) f.get(prefix + 'Met');
    String sku = (String) f.get(prefix + 'Sku');
    String prodName = (String) f.get(prefix + 'ProdName');
    String fase = (String) f.get(prefix + 'Fase');
    String pie = (String) f.get(prefix + 'Pie');
    String fam = (String) f.get(prefix + 'Fam');
    String eje = (String) f.get(prefix + 'Eje');

    query += ' AND Id IN (SELECT OpportunityId FROM OpportunityLineItem WHERE Product2Id != null';
    if (String.isNotBlank(sku)) { String safeSku = String.escapeSingleQuotes(sku); query += ' AND Product2.ProductCode = :safeSku'; }
    if (String.isNotBlank(univ)) { String safeUniv = String.escapeSingleQuotes(univ); query += ' AND Product2.Universo__c = :safeUniv'; }
    if (String.isNotBlank(col)) { String safeCol = String.escapeSingleQuotes(col); query += ' AND Product2.Coleccion__c = :safeCol'; }
    if (String.isNotBlank(cat)) { String safeCat = String.escapeSingleQuotes(cat); query += ' AND Product2.Categoria__c = :safeCat'; }
    if (String.isNotBlank(met)) { String safeMet = String.escapeSingleQuotes(met); query += ' AND Product2.Metal__c = :safeMet'; }
    if (String.isNotBlank(fase)) { String safeFase = String.escapeSingleQuotes(fase); query += ' AND Product2.Fase__c = :safeFase'; }
    if (String.isNotBlank(pie)) { String safePie = String.escapeSingleQuotes(pie); query += ' AND Product2.Piedra__c = :safePie'; }
    if (String.isNotBlank(fam)) { String safeFam = String.escapeSingleQuotes(fam); query += ' AND Product2.Familia__c = :safeFam'; }
    if (String.isNotBlank(eje)) { String safeEje = String.escapeSingleQuotes(eje); query += ' AND Product2.Eje__c = :safeEje'; }
    
    if (String.isNotBlank(prodName)) { 
        String likeProdName = '%' + String.escapeSingleQuotes(prodName) + '%'; 
        query += ' AND Product2.Name LIKE :likeProdName'; 
    }
    query += ')';

    Set<Id> ids = new Set<Id>();
    for (Opportunity o : Database.query(query)) { ids.add(o.AccountId); }
    return ids;
  }

  private static List<AccountWrapper> queryFinalAccounts(Set<Id> inclusionIds, Set<Id> exclusionIds, Map<String, Object> f) {
    User currentUser = [SELECT Id, Sucursal__c, Profile.Name FROM User WHERE Id = :UserInfo.getUserId() LIMIT 1];
    Boolean isAdmin = currentUser.Profile.Name == PROFILE_SYS_ADMIN;
    Boolean tienePermisoGlobal = FeatureManagement.checkPermission(PERMISO_VER_TODO) || isAdmin;

    String bq = (String) f.get('boutique');
    String vend = (String) f.get('vendedor');
    Set<Id> validUserIds = new Set<Id>();

    if (isAdmin) {
        if (String.isNotBlank(bq) || String.isNotBlank(vend)) {
            String userQuery = 'SELECT Id FROM User WHERE IsActive = true';
            if (String.isNotBlank(bq)) { String safeBq = String.escapeSingleQuotes(bq); userQuery += ' AND Sucursal__c = :safeBq'; }
            if (String.isNotBlank(vend)) { String safeVend = String.escapeSingleQuotes(vend); userQuery += ' AND Name = :safeVend'; }
            Map<Id, User> validUsers = new Map<Id, User>((List<User>)Database.query(userQuery));
            validUserIds = validUsers.keySet();
        }
    } else if (tienePermisoGlobal) {
        String sucursalGerente = String.isNotBlank(bq) ? bq : currentUser.Sucursal__c;
        String userQuery = 'SELECT Id FROM User WHERE IsActive = true';
        if (String.isNotBlank(sucursalGerente)) { String safeBq = String.escapeSingleQuotes(sucursalGerente); userQuery += ' AND Sucursal__c = :safeBq'; }
        if (String.isNotBlank(vend)) { String safeVend = String.escapeSingleQuotes(vend); userQuery += ' AND Name = :safeVend'; }
        Map<Id, User> validUsers = new Map<Id, User>((List<User>)Database.query(userQuery));
        validUserIds = validUsers.keySet();
    } else {
        validUserIds.add(currentUser.Id);
    }

    String query =
      'SELECT Id, Name, FirstName, LastName, PersonEmail, PersonContactId, Telefono_Cliente__pc, Acepta_ser_contactado__c, ' +
      'Segmento_SOB__c, LastActivityDate, Owner.Sucursal__c, Owner.Alias, Owner.Name, Monto_total_de_Transacciones__c, ' +
      '(SELECT Amount, CloseDate FROM Opportunities WHERE IsWon = true ORDER BY CloseDate DESC LIMIT 1) ' +
      'FROM Account WHERE IsPersonAccount = true AND Owner.IsActive = true';

    if (inclusionIds != null) {
      if (!exclusionIds.isEmpty()) inclusionIds.removeAll(exclusionIds);
      if (inclusionIds.isEmpty()) return new List<AccountWrapper>();
      query += ' AND Id IN :inclusionIds';
    } else if (!exclusionIds.isEmpty()) { query += ' AND Id NOT IN :exclusionIds'; }

    if (!validUserIds.isEmpty()) { query += ' AND OwnerId IN :validUserIds'; }

    String nom = (String) f.get('nombre'); String ape = (String) f.get('apellido');
    String sob = (String) f.get('sob'); String gen = (String) f.get('sexo');
    String mCumple = (String) f.get('mesCumple');
    
    String activityType = (String) f.get('tipoActivity');
    String lastContactMonths = (String) f.get('lastContactMonths');
    String montoMinStr = (String) f.get('montoMin');
    String montoMaxStr = (String) f.get('montoMax');

    // Sincronización de los Booleanos inyectados desde JS
    Boolean fAceptaContacto = f.containsKey('aceptaContacto') && f.get('aceptaContacto') != null ? Boolean.valueOf(f.get('aceptaContacto')) : false;
    Boolean fNoContactar    = f.containsKey('noContactar') && f.get('noContactar') != null ? Boolean.valueOf(f.get('noContactar')) : false;
    Boolean fEmailValido    = f.containsKey('emailValido') && f.get('emailValido') != null ? Boolean.valueOf(f.get('emailValido')) : false;

    if (String.isNotBlank(nom)) { String likeNom = '%' + String.escapeSingleQuotes(nom) + '%'; query += ' AND FirstName LIKE :likeNom'; }
    if (String.isNotBlank(ape)) { String likeApe = '%' + String.escapeSingleQuotes(ape) + '%'; query += ' AND LastName LIKE :likeApe'; }
    if (String.isNotBlank(sob)) { String safeSob = String.escapeSingleQuotes(sob); query += ' AND Segmento_SOB__c = :safeSob'; }
    if (String.isNotBlank(gen)) { String safeGen = String.escapeSingleQuotes(gen); query += ' AND Sexo__c = :safeGen'; }
    if (String.isNotBlank(mCumple)) { Integer m = Integer.valueOf(mCumple); query += ' AND CALENDAR_MONTH(Fecha_de_Cumpleanios__c) = :m'; }
    
    if (fAceptaContacto) { query += ' AND Acepta_ser_contactado__c = true'; }
    if (fNoContactar) { query += ' AND Acepta_ser_contactado__c = false'; }
    if (fEmailValido) { query += ' AND PersonEmail LIKE \'%@%\''; }

    if (String.isNotBlank(montoMinStr)) {
        Decimal mMin = Decimal.valueOf(montoMinStr);
        query += ' AND Monto_total_de_Transacciones__c >= :mMin';
    }
    if (String.isNotBlank(montoMaxStr)) {
        Decimal mMax = Decimal.valueOf(montoMaxStr);
        query += ' AND Monto_total_de_Transacciones__c <= :mMax';
    }

    if (String.isNotBlank(lastContactMonths)) {
        Integer monthsAgo = Integer.valueOf(lastContactMonths);
        Date targetDate = Date.today().addMonths(-monthsAgo);
        
        if (String.isNotBlank(activityType)) {
            String safeType = String.escapeSingleQuotes(activityType);
            String likeType = '%' + safeType + '%';
            query += ' AND Id IN (SELECT AccountId FROM Task WHERE (TaskSubtype = :safeType OR Subject LIKE :likeType) AND CreatedDate >= :targetDate)';
        } else { 
            query += ' AND LastActivityDate >= :targetDate'; 
        }
    }

    query += ' ORDER BY Name ASC LIMIT 1000';

    List<AccountWrapper> results = new List<AccountWrapper>();
    for (Account acc : Database.query(query)) { results.add(new AccountWrapper(acc)); }
    return results;
  }

  private static Date parseDate(Object d) {
    if (d == null || String.valueOf(d) == '') return null;
    try { return Date.valueOf(String.valueOf(d)); } catch (Exception e) { return null; }
  }

  private static Boolean hasBehaviorFilters(Map<String, Object> f, String prefix) {
    // Ampliado con todas las dimensiones de producto activas en el UI
    List<String> keys = new List<String>{'Start', 'End', 'Univ', 'Col', 'Cat', 'Met', 'Sku', 'ProdName', 'Fase', 'Pie', 'Fam', 'Eje'};
    for (String k : keys) {
        Object val = f.get(prefix + k);
        if (val != null && String.isNotBlank(String.valueOf(val))) { return true; }
    }
    return false;
  }

  public class AccountWrapper {
    @AuraEnabled public String id, name, email, phone, sob, boutique, owner, whatsappLink, whatsappLabel, profileUrl, lastProductBought, contactabilityIcon;
    @AuraEnabled public Id personContactId;
    @AuraEnabled public Decimal totalTransacciones = 0;
    @AuraEnabled public Date lastPurchaseDate;
    @AuraEnabled public Date lastActivityDate;

    public AccountWrapper(Account acc) {
      this.id = acc.Id; this.name = acc.Name; this.email = acc.PersonEmail; this.personContactId = acc.PersonContactId;
      this.phone = acc.Telefono_Cliente__pc; this.sob = acc.Segmento_SOB__c; 
      this.owner = acc.Owner.Name; this.lastActivityDate = acc.LastActivityDate; this.profileUrl = '/' + acc.Id;
      this.totalTransacciones = acc.Monto_total_de_Transacciones__c != null ? acc.Monto_total_de_Transacciones__c : 0;
      this.lastProductBought = 'Sin Compras registradas';
      this.contactabilityIcon = acc.Acepta_ser_contactado__c == true ? 'utility:check' : (acc.Acepta_ser_contactado__c == false ? 'utility:close' : 'utility:help');

      if (String.isNotBlank(acc.Owner.Sucursal__c)) { this.boutique = acc.Owner.Sucursal__c; } 
      else { this.boutique = String.isNotBlank(acc.Owner.Alias) ? acc.Owner.Alias : 'Sin Boutique'; }

      if (String.isNotBlank(this.phone)) {
        String cleanPhone = this.phone.replaceAll('[^0-9]', '');
        if (cleanPhone.length() == 10) cleanPhone = '52' + cleanPhone;
        if (cleanPhone.length() == 12) { this.whatsappLink = 'https://wa.me/' + cleanPhone; this.whatsappLabel = this.phone; } 
        else { this.whatsappLink = ''; this.whatsappLabel = 'Invalido'; }
      } else { this.whatsappLink = ''; this.whatsappLabel = ''; }

      if (acc.Opportunities != null && !acc.Opportunities.isEmpty()) { 
          Opportunity lastOpp = acc.Opportunities[0];
          this.lastPurchaseDate = lastOpp.CloseDate;
      }
    }
  }
}