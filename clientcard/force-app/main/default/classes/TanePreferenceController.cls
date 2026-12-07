/**
 * @description Clase controladora de arquitectura premium para la gestión y 
 * salvaguarda de consentimientos y personalización.
 * @author Angel Yair Vega Reyes
 */
public without sharing class TanePreferenceController {

    private static final String SIGNATURE_LIBRARY_NAME = 'Firma Consentimiento LFPDPPP y Aviso de Privacidad';

    @AuraEnabled(cacheable=true)
    public static Account searchClientData(String searchTerm) {
        if (String.isBlank(searchTerm)) return null;
        
        String term = searchTerm.trim();
        
        List<Account> accs = [
            SELECT Id, FirstName, LastName, PersonEmail, Phone, PersonMobilePhone, Lada__c,
                   Cliente_en_VENTANE__c, Age_Range__c, Anniversary_Date__c,
                   Preferred_Sucursal__c, Ring_Size__c, Boutique_Notes__c,
                   OptIn_Whatsapp__c, OptIn_Phone__c, OptIn_SMS__c,
                   Contact_Time_Pref__c, Contact_Frenquency__c,
                   Interest_Silver__c, Interest_Gold__c, Interest_Art_Home__c, 
                   Interest_Editions__c, Interest_Gifts__c,
                   Occasion_SelfGift__c, Occasion_Gift__c, Occasion_Investment__c, Occasion_Special__c,
                   Salutation, Apellido_Materno__c, Sexo__c, RFC__c,
                   Numero_Exterior__c, Numero_Interior__c, Colonia__c, Delegacion__c, Nacionalidad__c,
                   BillingStreet, BillingState, BillingPostalCode, BillingCountry
            FROM Account
            WHERE Cliente_en_VENTANE__c = :term
               OR PersonEmail = :term
               OR Phone = :term
               OR PersonMobilePhone = :term
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        
        return accs.isEmpty() ? null : accs[0];
    }

    @AuraEnabled
    public static Boolean checkDuplicateExists(String email, String phone) {
        if (String.isBlank(email) && String.isBlank(phone)) return false;
        
        if (String.isNotBlank(email)) {
            Integer accCount = [SELECT COUNT() FROM Account WHERE PersonEmail = :email WITH SYSTEM_MODE];
            Integer leadCount = [SELECT COUNT() FROM Lead WHERE Email = :email WITH SYSTEM_MODE];
            if (accCount > 0 || leadCount > 0) return true;
        }
        
        if (String.isNotBlank(phone)) {
            Integer accCountPhone = [SELECT COUNT() FROM Account WHERE (Phone = :phone OR PersonMobilePhone = :phone) WITH SYSTEM_MODE];
            Integer leadCountPhone = [SELECT COUNT() FROM Lead WHERE (Phone = :phone OR MobilePhone = :phone) WITH SYSTEM_MODE];
            if (accCountPhone > 0 || leadCountPhone > 0) return true;
        }
        
        return false;
    }

    @AuraEnabled
    public static String savePreferences(String payloadJson) {
        try {
            if (String.isBlank(payloadJson)) {
                throw new AuraHandledException('La carga útil de datos se encuentra vacía.');
            }

            PreferenceWrapper wrapper = (PreferenceWrapper) JSON.deserialize(payloadJson, PreferenceWrapper.class);
            SObject recordToSave;
            Boolean isLead = false;

            String safeFirstName = String.isNotBlank(wrapper.firstName) ? wrapper.firstName : '';
            String safeLastName = String.isNotBlank(wrapper.lastName) ? wrapper.lastName : 'Desconocido';

            if (String.isNotBlank(wrapper.recordId)) {
                Id recId = (Id) wrapper.recordId;
                if (recId.getSObjectType() == Account.sObjectType) {
                    recordToSave = new Account(Id = recId);
                } else {
                    recordToSave = new Lead(Id = recId);
                    isLead = true;
                }
            } else if (String.isNotBlank(wrapper.email)) {
                List<Account> existingAccs = [SELECT Id FROM Account WHERE PersonEmail = :wrapper.email WITH SYSTEM_MODE LIMIT 1];
                if (!existingAccs.isEmpty()) {
                    recordToSave = new Account(Id = existingAccs[0].Id);
                } else {
                    List<Lead> existingLeads = [SELECT Id FROM Lead WHERE Email = :wrapper.email WITH SYSTEM_MODE LIMIT 1];
                    if (!existingLeads.isEmpty()) {
                        recordToSave = new Lead(Id = existingLeads[0].Id);
                        isLead = true;
                    } else {
                        recordToSave = new Lead();
                        recordToSave.put('Company', (safeFirstName + ' ' + safeLastName).trim());
                        isLead = true;
                    }
                }
            } else {
                recordToSave = new Lead();
                recordToSave.put('Company', (safeFirstName + ' ' + safeLastName).trim());
                isLead = true;
            }

            recordToSave.put('FirstName', wrapper.firstName);
            recordToSave.put('LastName', wrapper.lastName);
            recordToSave.put('Phone', wrapper.phone);
            recordToSave.put('Lada__c', wrapper.lada);
            recordToSave.put('Boutique_Notes__c', wrapper.notes);

            if (isLead) {
                recordToSave.put('Email', wrapper.email);
                recordToSave.put('MobilePhone', wrapper.phone);
            } else {
                recordToSave.put('PersonEmail', wrapper.email);
                recordToSave.put('PersonBirthdate', wrapper.birthday);
                recordToSave.put('PersonMobilePhone', wrapper.phone);
                recordToSave.put('PersonHasOptedOutOfEmail', (wrapper.chEmail != null && !wrapper.chEmail));
            }

            recordToSave.put('Age_Range__c', wrapper.ageRange);
            recordToSave.put('Anniversary_Date__c', wrapper.anniversary);
            recordToSave.put('Preferred_Sucursal__c', wrapper.storePref);
            recordToSave.put('Ring_Size__c', wrapper.ringSize); 

            recordToSave.put('Aviso_Privacidad__c', wrapper.privacyAccepted);
            recordToSave.put('LFPDPPP_Compliance__c', wrapper.privacyAccepted);
            
            if (wrapper.privacyAccepted == true) {
                recordToSave.put('Privacy_Accepted_Date__c', Date.today());
            }

            recordToSave.put('OptIn_Whatsapp__c', wrapper.chWA != null ? wrapper.chWA : false);
            recordToSave.put('OptIn_Phone__c', wrapper.chPhone != null ? wrapper.chPhone : false);
            recordToSave.put('OptIn_SMS__c', wrapper.chSMS != null ? wrapper.chSMS : false);
            recordToSave.put('Contact_Time_Pref__c', wrapper.contactTime);
            recordToSave.put('Contact_Frenquency__c', wrapper.contactFreq);

            recordToSave.put('Interest_Silver__c', wrapper.intPlata);
            recordToSave.put('Interest_Gold__c', wrapper.intOro);
            recordToSave.put('Interest_Art_Home__c', wrapper.intObjetos);
            recordToSave.put('Interest_Editions__c', wrapper.intEdiciones);
            recordToSave.put('Interest_Gifts__c', (wrapper.intRegalos == true || wrapper.intBoda == true));

            recordToSave.put('Occasion_SelfGift__c', wrapper.occAutoregalo);
            recordToSave.put('Occasion_Gift__c', wrapper.occRegalo);
            recordToSave.put('Occasion_Investment__c', wrapper.occInversion);
            recordToSave.put('Occasion_Special__c', wrapper.occOcasion);

            // ─── Datos Fiscales / VENTANE ───
            // Estos campos alimentan directamente el payload que se envía a VENTANE
            // (VentaneSalesforceService.java) para que el cobro en boutique no falle
            // por datos faltantes o genéricos.
            recordToSave.put('Salutation', wrapper.salutation);
            recordToSave.put('Sexo__c', wrapper.sexo);
            recordToSave.put('Apellido_Materno__c', wrapper.apellidoMaterno);
            recordToSave.put('RFC__c', wrapper.rfc);
            recordToSave.put('Numero_Exterior__c', wrapper.numExt);
            recordToSave.put('Numero_Interior__c', wrapper.numInt);
            recordToSave.put('Colonia__c', wrapper.colonia);
            recordToSave.put('Delegacion__c', wrapper.delegacion);

            if (isLead) {
                recordToSave.put('Street', wrapper.street);
                recordToSave.put('PostalCode', wrapper.postalCode);
                recordToSave.put('State', wrapper.state);
                recordToSave.put('Country', wrapper.country);
            } else {
                recordToSave.put('BillingStreet', wrapper.street);
                recordToSave.put('BillingPostalCode', wrapper.postalCode);
                recordToSave.put('BillingState', wrapper.state);
                recordToSave.put('BillingCountry', wrapper.country);
                recordToSave.put('Nacionalidad__c', wrapper.nacionalidad);
            }

            // ─── Control de Uso del Desarrollo ───
            // Campo dedicado y aislado del audit trail estándar de Salesforce, ya que
            // LastModifiedBy/LastModifiedDate también se pisan con otros procesos
            // (ej. sincronización de vuelta desde VENTANE). Este par de campos identifica
            // específicamente la última vez que ALGUIEN usó este Preference Center.
            // FLS restringido a Administrador vía Setup (no se expone en el LWC).
            recordToSave.put('PC_Last_Updated_By__c', UserInfo.getUserId());
            recordToSave.put('PC_Last_Updated_Date__c', Datetime.now());

            Database.upsert(recordToSave, true, AccessLevel.SYSTEM_MODE);

            if (String.isNotBlank(wrapper.signatureBase64)) {
                attachSignature((Id)recordToSave.get('Id'), wrapper.signatureBase64);
            }

            return String.valueOf(recordToSave.get('Id'));

        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'TANE Core Error: ' + e.getMessage() + '\n' + e.getStackTraceString());
            throw new AuraHandledException('Error en la persistencia: ' + e.getMessage());
        }
    }

    /**
     * @description Sube la firma autógrafa como Salesforce File. Si la Librería
     * (ContentWorkspace) "Firma Consentimiento LFPDPPP y Aviso de Privacidad" existe,
     * el archivo se publica ahí directamente y además se enlaza al registro (Account/Lead)
     * para que siga apareciendo en sus Archivos relacionados. Si la Librería no existe
     * (o el nombre no coincide), cae de vuelta al comportamiento anterior: se adjunta
     * únicamente al registro.
     */
    private static void attachSignature(Id parentId, String base64Data) {
        try {
            String cleanBase64 = base64Data.substringAfter('base64,');
            if (String.isBlank(cleanBase64)) {
                cleanBase64 = base64Data;
            }

            Id libraryId = getSignatureLibraryId();

            ContentVersion fileLink = new ContentVersion();
            fileLink.VersionData = EncodingUtil.base64Decode(cleanBase64);
            fileLink.Title = 'Firma_PreferenceCenter_' + Datetime.now().getTime() + '.jpg';
            fileLink.PathOnClient = 'Signature_' + Datetime.now().getTime() + '.jpg';
            fileLink.FirstPublishLocationId = (libraryId != null) ? libraryId : parentId;

            Database.insert(fileLink, true, AccessLevel.SYSTEM_MODE);

            // Si se publicó directo en la Librería, enlazamos también el archivo
            // al Account/Lead para no perder trazabilidad por cliente.
            if (libraryId != null) {
                List<ContentVersion> inserted = [
                    SELECT ContentDocumentId FROM ContentVersion 
                    WHERE Id = :fileLink.Id 
                    WITH SYSTEM_MODE 
                    LIMIT 1
                ];
                if (!inserted.isEmpty() && inserted[0].ContentDocumentId != null) {
                    ContentDocumentLink cdl = new ContentDocumentLink();
                    cdl.ContentDocumentId = inserted[0].ContentDocumentId;
                    cdl.LinkedEntityId = parentId;
                    cdl.ShareType = 'V';
                    cdl.Visibility = 'AllUsers';
                    Database.insert(cdl, true, AccessLevel.SYSTEM_MODE);
                }
            }

        } catch (Exception e) {
            System.debug(LoggingLevel.ERROR, 'Error al resguardar la firma autógrafa en Files: ' + e.getMessage());
        }
    }

    private static Id getSignatureLibraryId() {
        List<ContentWorkspace> libs = [
            SELECT Id FROM ContentWorkspace 
            WHERE Name = :SIGNATURE_LIBRARY_NAME 
            WITH SYSTEM_MODE 
            LIMIT 1
        ];
        return libs.isEmpty() ? null : libs[0].Id;
    }

    public class PreferenceWrapper {
        public String recordId; 
        public String firstName; public String lastName; public String phone; public String lada;
        public String email; public String ageRange; public Date birthday;
        public Date anniversary; public String storePref; public String ringSize;
        public Boolean chEmail; public Boolean chWA; public Boolean chPhone;
        public Boolean chSMS; public String contactTime; public String contactFreq;
        public Boolean intPlata; public Boolean intOro; public Boolean intObjetos;
        public Boolean intEdiciones; public Boolean intRegalos; public Boolean intBoda;
        public Boolean occAutoregalo; public Boolean occRegalo; public Boolean occInversion;
        public Boolean occOcasion; public Boolean privacyAccepted; public String signatureBase64;
        public String notes;

        // ─── Datos Fiscales / VENTANE ───
        // Salutation y Sexo viven en el Step 1 (Perfil) del wizard; el resto vive
        // en su propia pestaña "Datos Fiscales".
        public String salutation; public String sexo;
        public String apellidoMaterno; public String rfc;
        public String street; public String numExt; public String numInt;
        public String colonia; public String delegacion; public String postalCode;
        public String state; public String country; public String nacionalidad;
    }
}