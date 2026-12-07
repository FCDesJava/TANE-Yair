import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

import getMetadataOptions from '@salesforce/apex/ClientTargetingController.getMetadataOptions';
import getVendedoresBySucursal from '@salesforce/apex/ClientTargetingController.getVendedoresBySucursal';
import segmentClients from '@salesforce/apex/ClientTargetingController.segmentClients';
import registrarInteraccionClienteling from '@salesforce/apex/ClientTargetingController.registrarInteraccionClienteling';
import getWhatsAppLibraries from '@salesforce/apex/ClientTargetingController.getWhatsAppLibraries';
import searchWhatsAppAssets from '@salesforce/apex/ClientTargetingController.searchWhatsAppAssets';

export default class ClientTargetingMobile extends LightningElement {

    // ── Estado general ──────────────────────────────────────────
    @track isLoading = false;
    @track accounts = [];
    @track selectedClients = [];

    // ── Paginación mobile: bloques explícitos, sin scroll infinito ──
    rowLimit = 25;
    rowOffset = 0;
    @track hasMoreRecords = false;
    @track isLoadingMore = false;

    // ── Catálogos maestros (para autocompletar / reset) ──────────
    masterBoutiqueOptions = [];
    masterSobOptions = [];

    // ── Opciones visibles en UI ───────────────────────────────────
    @track boutiqueOptions = [];
    @track vendedorOptions = [{ label: '-- Todos los Asesores --', value: '' }];
    @track sobOptions = [];
    @track engagementStatusOptions = [];
    @track libraryOptions = [{ label: '-- Selecciona una Biblioteca --', value: '' }];
    @track assetOptions = [];
    _assetMap = {};

    // ── WhatsApp ───────────────────────────────────────────────────
    @track selectedLibraryId = '';
    @track assetSearchKeyword = '';
    @track selectedAssetUrl = '';
    @track selectedAssetName = '';
    _assetDocumentId = '';
    searchTimeout;

    // ── Filtros simplificados (subset mobile-friendly) ───────────
    @track filters = {
        boutique: '',
        vendedor: '',
        nombre: '',
        apellido: '',
        sob: [],
        emailSearch: '',
        phoneSearch: '',
        aceptaContacto: '',
        activeEngagementValue: '',
        lastContactMonths: ''
    };

    @track stateButtons = {
        aceptaContacto: true,
        noContactar: false,
        emailValido: true,
        sinContacto3: false,
        sinContacto6: false,
        sinContacto9: false
    };

    // ── Acordeón: cerrado por defecto en mobile ───────────────────
    @track activeSectionName = '';

    // ─────────────────────────────────────────────────────────────
    // GETTERS
    // ─────────────────────────────────────────────────────────────
    get isTableEmpty() {
        return !this.accounts || this.accounts.length === 0;
    }

    get accountCount() {
        return this.accounts ? this.accounts.length : 0;
    }

    get isDownloadDisabled() {
        return !this._assetDocumentId;
    }

    get isSearchDisabled() {
        return this.isLoading;
    }

    get loadMoreLabel() {
        return this.isLoadingMore ? 'Cargando...' : 'Cargar Más Clientes';
    }

    // ─────────────────────────────────────────────────────────────
    // WIRE: Metadata inicial
    // ─────────────────────────────────────────────────────────────
    @wire(getMetadataOptions)
    wiredMetadata({ error, data }) {
        if (data) {
            this.masterBoutiqueOptions = data.boutiques || [];
            this.masterSobOptions = data.segmentosSOB || [];

            this.boutiqueOptions = [...this.masterBoutiqueOptions];
            this.sobOptions = [...this.masterSobOptions];
            this.engagementStatusOptions = data.engagementStatus || [];

            this.loadLibraries();
        } else if (error) {
            this.showToast('Error de Carga', 'No se pudieron cargar los catálogos.', 'error');
        }
    }

    loadLibraries() {
        getWhatsAppLibraries()
            .then(result => {
                if (result) this.libraryOptions = result;
            })
            .catch(err => console.error(err));
    }

    // ─────────────────────────────────────────────────────────────
    // ACORDEÓN
    // ─────────────────────────────────────────────────────────────
    handleSectionToggle(event) {
        this.activeSectionName = event.detail.openSections;
    }

    // ─────────────────────────────────────────────────────────────
    // FILTROS: inputs genéricos
    // ─────────────────────────────────────────────────────────────
    handleBoutiqueChange(event) {
        const selectedBoutique = event.target.value;
        this.filters = { ...this.filters, boutique: selectedBoutique, vendedor: '' };
        if (!selectedBoutique) {
            this.vendedorOptions = [{ label: '-- Todos los Asesores --', value: '' }];
            return;
        }
        getVendedoresBySucursal({ boutique: selectedBoutique })
            .then(result => { this.vendedorOptions = result; })
            .catch(err => console.error(err));
    }

    handleInputChange(event) {
        const field = event.target.name;
        const value = event.target.value;
        this.filters = { ...this.filters, [field]: value };
    }

    handleSobChange(event) {
        this.filters = { ...this.filters, sob: event.detail.value };
    }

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

    handleQuickFilter(event) {
        const buttonName = event.target.name;

        this.stateButtons.sinContacto3 = false;
        this.stateButtons.sinContacto6 = false;
        this.stateButtons.sinContacto9 = false;

        if (buttonName === 'sinContacto3') this.stateButtons.sinContacto3 = true;
        if (buttonName === 'sinContacto6') this.stateButtons.sinContacto6 = true;
        if (buttonName === 'sinContacto9') this.stateButtons.sinContacto9 = true;

        let monthsValue = '';
        if (this.stateButtons.sinContacto3) monthsValue = '3';
        else if (this.stateButtons.sinContacto6) monthsValue = '6';
        else if (this.stateButtons.sinContacto9) monthsValue = '9';

        this.filters = { ...this.filters, lastContactMonths: monthsValue };
    }

    // ─────────────────────────────────────────────────────────────
    // BÚSQUEDA: primer bloque
    // ─────────────────────────────────────────────────────────────
    handleSearch() {
        this.isLoading = true;
        this.accounts = [];
        this.selectedClients = [];
        this.rowOffset = 0;
        this.hasMoreRecords = false;
        this.activeSectionName = ''; // colapsa filtros al buscar, prioriza resultados

        this.fetchClients(false);
    }

    // ─────────────────────────────────────────────────────────────
    // BÚSQUEDA: botón explícito "Cargar Más" (sin scroll infinito)
    // ─────────────────────────────────────────────────────────────
    handleLoadMore() {
        if (this.isLoadingMore) return;

        this.rowOffset += this.rowLimit;

        if (this.rowOffset >= 2000) {
            this.hasMoreRecords = false;
            this.showToast('Límite de Visibilidad', 'Has llegado al máximo de 2,000 registros. Refina los filtros.', 'info');
            return;
        }

        this.isLoadingMore = true;
        this.fetchClients(true);
    }

    // ─────────────────────────────────────────────────────────────
    // MOTOR CENTRALIZADO DE EXTRACCIÓN
    // ─────────────────────────────────────────────────────────────
    fetchClients(isLoadMore) {
        const finalFilters = {
            ...this.filters,
            aceptaContacto: this.stateButtons.aceptaContacto,
            noContactar: this.stateButtons.noContactar,
            emailValido: this.stateButtons.emailValido,
            limitSize: this.rowLimit,
            offsetSize: this.rowOffset
        };

        segmentClients({ filters: finalFilters })
            .then(result => {
                const processedResult = result.map(acc => {
                    return { ...acc, isPhoneInvalid: !acc.whatsappLink };
                });

                const filteredResult = this.stateButtons.emailValido
                    ? processedResult.filter(acc => acc.email && acc.email.includes('@'))
                    : processedResult;

                if (isLoadMore) {
                    this.accounts = [...this.accounts, ...filteredResult];
                } else {
                    this.accounts = filteredResult;
                    if (this.accounts.length > 0) {
                        this.showToast('Búsqueda Exitosa', `${this.accounts.length} clientes localizados.`, 'success');
                    }
                }

                this.hasMoreRecords = result.length >= this.rowLimit;
            })
            .catch(error => {
                this.hasMoreRecords = false;
                this.showToast('Error de Ejecución', error.body?.message || 'Error en la consulta', 'error');
            })
            .finally(() => {
                this.isLoading = false;
                this.isLoadingMore = false;
            });
    }

    // ─────────────────────────────────────────────────────────────
    // WHATSAPP — link externo nativo ('_system' para Mobile App)
    // ─────────────────────────────────────────────────────────────
    handleWhatsAppClick(event) {
        event.preventDefault();
        const accId = event.currentTarget.dataset.id;
        const waLink = event.currentTarget.dataset.link;

        if (!waLink) {
            this.showToast('Teléfono Inválido', 'Este cliente no tiene un número de WhatsApp válido.', 'warning');
            return;
        }

        registrarInteraccionClienteling({ accountId: accId, tipoContacto: 'WhatsApp' })
            .catch(err => console.error('Error registrando interacción:', err));

        // '_system' abre el navegador/app nativa de WhatsApp en Salesforce Mobile App
        window.open(waLink, '_system');
    }

    // ─────────────────────────────────────────────────────────────
    // WHATSAPP — Librería de Assets
    // ─────────────────────────────────────────────────────────────
    handleLibraryChange(event) {
        this.selectedLibraryId = event.target.value;
        this.selectedAssetUrl = '';
        this.selectedAssetName = '';
        this._assetDocumentId = '';
        this.assetOptions = [];
        this._assetMap = {};
        if (this.selectedLibraryId) {
            this._loadAssets();
        }
    }

    handleAssetSearch(event) {
        this.assetSearchKeyword = event.target.value;
        clearTimeout(this.searchTimeout);
        this.searchTimeout = setTimeout(() => { this._loadAssets(); }, 450);
    }

    _loadAssets() {
        searchWhatsAppAssets({
            libraryId: this.selectedLibraryId,
            keyword: this.assetSearchKeyword
        })
            .then(result => {
                this._assetMap = {};
                this.assetOptions = (result || []).map(a => {
                    this._assetMap[a.value] = a;
                    return { label: a.label, value: a.value };
                });
            })
            .catch(err => {
                console.error('Error cargando assets WA:', err);
                this.showToast('Error', 'No se pudieron cargar los archivos.', 'error');
            });
    }

    handleAssetSelect(event) {
        const docId = event.target.value;
        const asset = this._assetMap && this._assetMap[docId];
        if (asset) {
            this.selectedAssetUrl = asset.url;
            this.selectedAssetName = asset.label;
            this._assetDocumentId = docId;
        }
    }

    handleDownload() {
        if (this._assetDocumentId) {
            window.open(
                `/sfc/servlet.shepherd/document/download/${this._assetDocumentId}`,
                '_system'
            );
        } else {
            this.showToast('Sin Asset', 'Selecciona un archivo antes de descargar.', 'warning');
        }
    }

    // ─────────────────────────────────────────────────────────────
    // UTILIDADES
    // ─────────────────────────────────────────────────────────────
    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}