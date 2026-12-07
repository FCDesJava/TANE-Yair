import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getMetadataOptions from '@salesforce/apex/ClientTargetingController.getMetadataOptions';
import getVendedoresBySucursal from '@salesforce/apex/ClientTargetingController.getVendedoresBySucursal';
import segmentClients from '@salesforce/apex/ClientTargetingController.segmentClients';
import addMembersToCampaign from '@salesforce/apex/ClientTargetingController.addMembersToCampaign';
import registrarInteraccionClienteling from '@salesforce/apex/ClientTargetingController.registrarInteraccionClienteling';
import enviarPlantillaMasiva from '@salesforce/apex/ClientTargetingController.enviarPlantillaMasiva';
import getWhatsAppLibraries from '@salesforce/apex/ClientTargetingController.getWhatsAppLibraries'; 
import searchWhatsAppAssets from '@salesforce/apex/ClientTargetingController.searchWhatsAppAssets'; 

const COLUMNS = [
    { label: 'Nombre', fieldName: 'profileUrl', type: 'url', typeAttributes: { label: { fieldName: 'name' }, target: '_blank' } },
    { label: 'Boutique', fieldName: 'boutique' },
    { label: 'Asesor', fieldName: 'owner' },
    { label: 'Segmento', fieldName: 'sob' },
    { label: 'Life Time Spend', fieldName: 'totalTransacciones', type: 'currency', typeAttributes: { currencyCode: 'MXN' } },
    { label: 'Última Compra', fieldName: 'lastPurchaseDate', type: 'date' },
    { label: 'Último Contacto', fieldName: 'lastActivityDate', type: 'date' },
    {
        label: 'WhatsApp',
        type: 'button',
        typeAttributes: {
            label: { fieldName: 'whatsappLabel' },
            name: 'send_whatsapp',
            variant: 'success',
            iconName: 'utility:whatsapp',
            disabled: { fieldName: 'isPhoneInvalid' }
        }
    }
];

export default class ClientTargeting extends LightningElement {
    
    @track accounts = [];
    @track isLoading = false;
    @track targetCampaignId = '';
    @track selectedTemplateId = ''; 
    columns = COLUMNS;

    @track customWAMessage = '';
    @track selectedClients = [];

    rowLimit = 50;
    rowOffset = 0;
    @track isInfiniteLoadingEnabled = true;

    @track libraryOptions = [{ label: '-- Selecciona una Biblioteca --', value: '' }];
    @track selectedLibraryId = ''; 
    @track assetSearchKeyword = '';
    @track selectedAssetUrl = '';
    @track selectedAssetName = '';
    searchTimeout; 
    @track engagementStatus = [];
    @track assetOptions = [];
    @track assetMap = {};
    @track assetDocumentId = '';


    masterBoutiqueOptions = [];
    masterSobOptions = [];
    masterFaseOptions = [];
    masterColOptions = [];
    masterCatOptions = [];
    masterMetOptions = [];
    masterEjeOptions = []; 
    masterPiedraOptions = []; 

    @track boutiqueOptions = [];
    @track vendedorOptions = [{ label: '-- Todos los Asesores --', value: '' }];
    @track sobOptions = [];
    @track faseOptions = [];
    @track nacOptions = [];
    @track mesOptions = [];
    @track colOptions = [];
    @track catOptions = [];
    @track metOptions = [];
    @track ejeOptions = []; 
    @track piedraOptions = []; 
    @track templateOptions = [];

    @track stateButtons = {
        sobActive: false,
        aceptaContacto: true,
        noContactar: false,
        emailValido: true,
        // --- NUEVA NOMENCLATURA ---
        sinContacto3: false,
        sinContacto6: false,
        sinContacto9: false,
        activityMode: 'inclusion' 
    };

    @track filters = {
        boutique: '', vendedor: '', nombre: '', apellido: '', sob: [], sexo: '', nacionalidad: '', mesCumple: '',
        emailSearch: '', phoneSearch: '', rfcSearch: '', ventaneSearch: '', 
        aceptaContacto: '', activeEngagementValue: '', 
        activityStartDate: '', activityEndDate: '', activityMode: 'inclusion', lastContactMonths: '',
        montoMin: '', montoMax: '', montoYTD: '', montoLY: '', montoTotal: '',
        hasStart: null, hasEnd: null, hasProdName: '', hasProdSku: '', hasFase: [],
        hasCol: [], hasCat: [], hasMet: [], hasEje: [], hasPiedra: [], 
        notStart: null, notEnd: null, notProdName: '', notProdSku: '', notFase: [],
        notCol: [], notCat: [], notMet: [], notEje: [], notPiedra: []
    };

    sexoOptions = [
        { label: '-- Todos --', value: '' },
        { label: 'Femenino', value: 'Femenino' },
        { label: 'Masculino', value: 'Masculino' }
    ];

    get isSendDisabled() { return this.selectedClients.length === 0 || !this.customWAMessage; }
    get isTableEmpty() { return this.accounts == null || this.accounts.length === 0; }
    get isExclusionActive() { return this.stateButtons.activityMode === 'exclusion'; }

    @wire(getMetadataOptions)
    wiredMetadata({ error, data }) {
        if (data) {
            this.masterBoutiqueOptions = data.boutiques || [];
            this.masterSobOptions = data.segmentosSOB || [];
            this.masterFaseOptions = data.fasesProducto || [];
            this.masterColOptions = data.colecciones || [];
            this.masterCatOptions = data.categorias || [];
            this.masterMetOptions = data.metales || [];
            this.masterEjeOptions = data.ejes || []; 
            this.masterPiedraOptions = data.piedras || []; 

            this.boutiqueOptions = [...this.masterBoutiqueOptions];
            this.sobOptions = [...this.masterSobOptions];
            this.faseOptions = [...this.masterFaseOptions];
            this.colOptions = [...this.masterColOptions];
            this.catOptions = [...this.masterCatOptions];
            this.metOptions = [...this.masterMetOptions];
            this.ejeOptions = [...this.masterEjeOptions];
            this.piedraOptions = [...this.masterPiedraOptions];

            this.nacOptions = data.nacionalidades || [];
            this.mesOptions = data.meses || [];
            this.engagementStatusOptions = data.engagementStatus || [];
            this.templateOptions = data.plantillasEmail || [];
            
            this.loadLibraries();
        } else if (error) {
            this.showToast('Error de Carga', 'No se pudieron cargar los catálogos.', 'error');
        }
    }

    loadLibraries() {
        getWhatsAppLibraries().then(result => { if (result) this.libraryOptions = result; }).catch(err => { console.error(err); });
    }

    handleBoutiqueChange(event) {
        const selectedBoutique = event.target.value;
        this.filters = { ...this.filters, boutique: selectedBoutique, vendedor: '' };
        if (!selectedBoutique) {
            this.vendedorOptions = [{ label: '-- Todos los Asesores --', value: '' }];
            return;
        }
        getVendedoresBySucursal({ boutique: selectedBoutique }).then(result => { this.vendedorOptions = result; });
    }

    handleInputChange(event) {
        const field = event.target.name;
        const value = event.target.value;
        if (field === 'targetCampaignId') { this.targetCampaignId = value; }
        else { this.filters = { ...this.filters, [field]: value }; }
    }

    // --- LÓGICA REFACTORIZADA PARA FILTROS DE ACTIVIDAD ---

    handleQuickFilter(event) {
        const buttonName = event.target.name; 

        // Guardamos el estado del botón que se acaba de presionar
        const wasActive = this.stateButtons[buttonName];

        // Apagamos todos los botones por defecto (mutuamente exclusivos)
        this.stateButtons.sinContacto3 = false;
        this.stateButtons.sinContacto6 = false;
        this.stateButtons.sinContacto9 = false;

        // Si no estaba activo, lo encendemos. Si ya estaba activo, se queda apagado (toggle)
        if (!wasActive) {
            this.stateButtons[buttonName] = true;
        }

        // Asignamos el valor exacto para el Backend
        let monthsValue = '';
        if (this.stateButtons.sinContacto3) monthsValue = '3';
        if (this.stateButtons.sinContacto6) monthsValue = '6';
        if (this.stateButtons.sinContacto9) monthsValue = '9';

        // Actualizamos el payload de filtros
        this.filters = { ...this.filters, lastContactMonths: monthsValue };
    }

    // --- RESTO DEL CONTROLADOR MANTENIENDO INTEGRIDAD ---

    toggleStateButton(event) {
        const buttonName = event.target.name;
        this.stateButtons = { ...this.stateButtons, [buttonName]: !this.stateButtons[buttonName] };

        let valAcepta = this.filters.aceptaContacto;
        if (buttonName === 'aceptaContacto') {
            valAcepta = this.stateButtons.aceptaContacto ? 'true' : '';
            if (this.stateButtons.aceptaContacto) this.stateButtons.noContactar = false;
        }
        if (buttonName === 'noContactar') {
            valAcepta = this.stateButtons.noContactar ? 'false' : '';
            if (this.stateButtons.noContactar) this.stateButtons.aceptaContacto = false;
        }
        this.filters = { ...this.filters, aceptaContacto: valAcepta };
    }

    handleActivityModeToggle(event) {
        const mode = event.target.checked ? 'exclusion' : 'inclusion';
        this.stateButtons.activityMode = mode;
        this.filters = { ...this.filters, activityMode: mode };
    }


    // 1. Ejecución Inicial al presionar "Escanear Clientes"
    handleSearch() {
        this.isLoading = true; // Activa spinner principal de pantalla
        this.accounts = [];    // Limpia tabla
        this.selectedClients = []; 
        this.rowOffset = 0;    // Resetea paginación al inicio
        this.isInfiniteLoadingEnabled = true; // Rehabilita el scroll
        
        this.fetchClients(false, null);
    }

    // 2. Ejecución Subsecuente al hacer scroll hasta el fondo
    loadMoreData(event) {
        const targetDatatable = event.target;
        
        if (!this.isInfiniteLoadingEnabled) {
            targetDatatable.isLoading = false;
            return;
        }

        targetDatatable.isLoading = true; // Activa spinner interno de la tabla inferior
        this.rowOffset += this.rowLimit;  // Incrementa bloque (Ej. salta del 0 al 50)

        // Protección arquitectónica contra Hard Limit de Salesforce SOQL
        if(this.rowOffset >= 2000){
            this.isInfiniteLoadingEnabled = false;
            targetDatatable.isLoading = false;
            this.showToast('Límite de Visibilidad', 'Has llegado al máximo de 2,000 registros visibles. Refina los filtros para ser más específico.', 'info');
            return;
        }

        this.fetchClients(true, targetDatatable);
    }

    // 3. Motor Centralizado de Extracción
    fetchClients(isLoadMore, targetDatatable) {
        const finalFilters = {
            ...this.filters,
            aceptaContacto: this.stateButtons.aceptaContacto,
            noContactar: this.stateButtons.noContactar,
            emailValido: this.stateButtons.emailValido,
            limitSize: this.rowLimit,     // Inyección hacia el Map<String,Object> de Apex
            offsetSize: this.rowOffset    // Inyección hacia el Map<String,Object> de Apex
        };

        segmentClients({ filters: finalFilters })
            .then(result => {
                const processedResult = result.map(acc => {
                    return { ...acc, isPhoneInvalid: !acc.whatsappLink };
                });
                
                // Filtrado Post-Búsqueda de UI
                const filteredResult = this.stateButtons.emailValido 
                    ? processedResult.filter(acc => acc.email && acc.email.includes('@')) 
                    : processedResult;

                // Si es un scroll, concatenamos. Si es nueva búsqueda, reemplazamos.
                if (isLoadMore) {
                    this.accounts = [...this.accounts, ...filteredResult];
                } else {
                    this.accounts = filteredResult;
                    if(this.accounts.length > 0) {
                        this.showToast('Segmentación Exitosa', 'Registros localizados. Desplázate hacia abajo en la tabla para cargar más clientes.', 'success');
                    }
                }

                // Desactivar el detector de scroll si el servidor devolvió menos registros que el límite pedido (fin de la base)
                if (result.length < this.rowLimit) {
                    this.isInfiniteLoadingEnabled = false;
                }
            })
            .catch(error => {
                this.isInfiniteLoadingEnabled = false;
                this.showToast('Error de Ejecución', error.body?.message || 'Error en la consulta nativa SOQL', 'error');
            })
            .finally(() => { 
                if (isLoadMore && targetDatatable) {
                    targetDatatable.isLoading = false; // Apagar spinner de la tabla
                } else {
                    this.isLoading = false; // Apagar spinner principal de la pantalla
                }
            });
    }

    // --- ACCIONES SECUNDARIAS ---

    handleAddToCampaign() {
        if (!this.targetCampaignId) {
            this.showToast('Campo Obligatorio', 'Digita un ID de Campaña válido de Salesforce Core.', 'warning');
            return;
        }
        this.isLoading = true;
        const targetList = this.selectedClients.length > 0 ? this.selectedClients : this.accounts;
        const contactIds = targetList.map(acc => acc.personContactId).filter(id => id);

        addMembersToCampaign({ contactIds: contactIds, campaignId: this.targetCampaignId })
            .then(() => {
                this.showToast('Éxito', `Estructura de campaña actualizada con ${contactIds.length} miembros.`, 'success');
                this.targetCampaignId = '';
            })
            .catch(error => { this.showToast('Fallo de Operación', error.body?.message || 'Error de privilegios DML', 'error'); })
            .finally(() => { this.isLoading = false; });
    }

    handleSendTemplate() {
        if (!this.selectedTemplateId) {
            this.showToast('Atención', 'Selecciona una plantilla oficial antes de ejecutar el contacto corporativo.', 'warning');
            return;
        }
        this.isLoading = true;
        const targetList = this.selectedClients.length > 0 ? this.selectedClients : this.accounts;
        const contactIds = targetList.map(acc => acc.personContactId).filter(id => id);

        enviarPlantillaMasiva({ contactIds: contactIds, templateId: this.selectedTemplateId })
            .then(() => { this.showToast('Mailing Completado', `La comunicación masiva se ha procesado para ${contactIds.length} destinatarios.`, 'success'); })
            .catch(error => { this.showToast('Fallo en Servidor Correo', error.body?.message || 'Error al procesar la cola de salida.', 'error'); })
            .finally(() => { this.isLoading = false; });
    }

    handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;
        if (actionName === 'send_whatsapp') {
            registrarInteraccionClienteling({ accountId: row.id, tipoContacto: 'WhatsApp' });
            window.open(row.whatsappLink, '_blank');
        }
    }

    
    exportToCSV() {
        if (this.accounts.length === 0) return;
        const headers = ['Nombre', 'Email', 'WhatsApp', 'Boutique', 'Vendedor', 'Ultima Actividad', 'Monto Transaccionado', 'Fecha Ult. Compra'];
        const rows = this.accounts.map(acc => {
            return [
                `"${acc.name}"`, `"${acc.email || ''}"`, `"${acc.whatsappLabel || ''}"`,
                `"${acc.boutique || ''}"`, `"${acc.owner || ''}"`, acc.lastActivityDate || '',
                acc.totalTransacciones, acc.lastPurchaseDate || ''
            ];
        });

        let csvContent = "data:text/csv;charset=utf-8,\uFEFF" + headers.join(",") + "\n" + rows.map(e => e.join(",")).join("\n");
        const encodedUri = encodeURI(csvContent);
        const link = document.createElement("a");
        link.setAttribute("href", encodedUri);
        link.setAttribute("download", `Audience_Segment_${new Date().toISOString().slice(0,10)}.csv`);
        document.body.appendChild(link);
        link.click();
        document.body.removeChild(link);
    }

      handleLibraryChange(event) {
        this.selectedLibraryId  = event.target.value;
        this.selectedAssetUrl   = '';
        this.selectedAssetName  = '';
        this._assetDocumentId   = '';
        this.assetOptions       = [];
        this._assetMap          = {};
        if (this.selectedLibraryId) {
            this._loadAssets();
        }
    }
 
    // ── WhatsApp: búsqueda por keyword (debounce 450ms) ─────────
    handleAssetSearch(event) {
        this.assetSearchKeyword = event.target.value;
        clearTimeout(this.searchTimeout);
        this.searchTimeout = setTimeout(() => { this._loadAssets(); }, 450);
    }
 
    // ── WhatsApp: motor interno de búsqueda (privado) ───────────
    _loadAssets() {
        searchWhatsAppAssets({
            libraryId : this.selectedLibraryId,
            keyword   : this.assetSearchKeyword
        })
        .then(result => {
            this._assetMap  = {};
            this.assetOptions = (result || []).map(a => {
                this._assetMap[a.value] = a;          // índice docId → asset
                return { label: a.label, value: a.value };
            });
        })
        .catch(err => {
            console.error('Error cargando assets WA:', err);
            this.showToast('Error', 'No se pudieron cargar los archivos.', 'error');
        });
    }
 
    // ── WhatsApp: selección de un asset de la lista ──────────────
    handleAssetSelect(event) {
        const docId = event.target.value;
        const asset = this._assetMap && this._assetMap[docId];
        if (asset) {
            this.selectedAssetUrl  = asset.url;
            this.selectedAssetName = asset.label;
            this._assetDocumentId  = docId;
        }
    }
 
    // ── WhatsApp: descarga del asset seleccionado ────────────────
    handleDownload() {
        if (this._assetDocumentId) {
            window.open(
                `/sfc/servlet.shepherd/document/download/${this._assetDocumentId}`,
                '_blank'
            );
        } else {
            this.showToast('Sin Asset', 'Selecciona un archivo antes de descargar.', 'warning');
        }
    }
 
    // ── Plantilla de email ───────────────────────────────────────
    handleTemplateChange(event) {
        this.selectedTemplateId = event.target.value;
    }
 
    // ── SOB checkboxes múltiples ─────────────────────────────────
    handleSobMultipleChange(event) {
        this.filters = { ...this.filters, sob: event.detail.value };
    }
 
    // ── Autocomplete en combobox (filtra mientras el usuario escribe) ──
    handleAutocompleteFilter(event) {
        const field   = event.target.name;
        const typed   = (event.target.value || '').toLowerCase();
 
        const masterMap = {
            hasFase:   this.masterFaseOptions,   notFase:   this.masterFaseOptions,
            hasCol:    this.masterColOptions,    notCol:    this.masterColOptions,
            hasCat:    this.masterCatOptions,    notCat:    this.masterCatOptions,
            hasMet:    this.masterMetOptions,    notMet:    this.masterMetOptions,
            hasEje:    this.masterEjeOptions,    notEje:    this.masterEjeOptions,
            hasPiedra: this.masterPiedraOptions, notPiedra: this.masterPiedraOptions
        };
        const propMap = {
            hasFase:   'faseOptions',   notFase:   'faseOptions',
            hasCol:    'colOptions',    notCol:    'colOptions',
            hasCat:    'catOptions',    notCat:    'catOptions',
            hasMet:    'metOptions',    notMet:    'metOptions',
            hasEje:    'ejeOptions',    notEje:    'ejeOptions',
            hasPiedra: 'piedraOptions', notPiedra: 'piedraOptions'
        };
 
        if (!masterMap[field] || !typed) return;
 
        this[propMap[field]] = masterMap[field].filter(opt =>
            opt.label.toLowerCase().includes(typed)
        );
    }
 
    // ── Reset al options master cuando cierra el combobox ────────
    resetAutocompleteOptions(event) {
        const field = event.target.name;
        const masterMap = {
            hasFase:   this.masterFaseOptions,   notFase:   this.masterFaseOptions,
            hasCol:    this.masterColOptions,    notCol:    this.masterColOptions,
            hasCat:    this.masterCatOptions,    notCat:    this.masterCatOptions,
            hasMet:    this.masterMetOptions,    notMet:    this.masterMetOptions,
            hasEje:    this.masterEjeOptions,    notEje:    this.masterEjeOptions,
            hasPiedra: this.masterPiedraOptions, notPiedra: this.masterPiedraOptions
        };
        const propMap = {
            hasFase:   'faseOptions',   notFase:   'faseOptions',
            hasCol:    'colOptions',    notCol:    'colOptions',
            hasCat:    'catOptions',    notCat:    'catOptions',
            hasMet:    'metOptions',    notMet:    'metOptions',
            hasEje:    'ejeOptions',    notEje:    'ejeOptions',
            hasPiedra: 'piedraOptions', notPiedra: 'piedraOptions'
        };
        if (propMap[field]) {
            this[propMap[field]] = [...masterMap[field]];
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}