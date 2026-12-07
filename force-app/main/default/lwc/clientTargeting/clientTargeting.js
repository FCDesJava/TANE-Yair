import { LightningElement, track, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import { NavigationMixin } from 'lightning/navigation';

// Importación de métodos Apex (Controller V2.0)
import getInitialContext from '@salesforce/apex/ClientTargetingController.getInitialContext';
import getMetadataOptions from '@salesforce/apex/ClientTargetingController.getMetadataOptions';
import getVendedoresBySucursal from '@salesforce/apex/ClientTargetingController.getVendedoresBySucursal';
import segmentClients from '@salesforce/apex/ClientTargetingController.segmentClients';
import logContactActivity from '@salesforce/apex/ClientTargetingController.logContactActivity';

export default class ClientTargeting extends NavigationMixin(LightningElement) {
    
    @track accounts = [];
    @track isLoading = false;
    @track userContext = { isReadOnlyBoutique: false, isReadOnlyVendedor: false };

    // --- OPCIONES DINÁMICAS ---
    @track boutiqueOptions = [];
    @track vendedorOptions = [];
    @track sobOptions = [];
    @track nacOptions = [];
    @track mesOptions = [];
    @track univOptions = [];
    @track colOptions = [];
    @track catOptions = [];
    @track metOptions = [];
    @track pieOptions = [];
    @track famOptions = [];
    @track ejeOptions = [];

    // --- ESTADO DE FILTROS V2.0 (Soporta búsqueda manual LIKE) ---
    @track filters = {
        boutique: '', vendedor: '', nombre: '', sob: '',
        hasStart: null, hasEnd: null, hasUniv: '', hasCol: '', hasCat: '', hasMet: '', hasPie: '', hasFam: '', hasEje: '',
        notStart: null, notEnd: null, notUniv: '', notCol: '', notCat: '', notMet: '', notPie: '', notFam: '', notEje: ''
    };

    // Columnas Actualizadas: Wording "Último Contacto" y Menú de Acciones OTB
    columns = [
        { label: 'Cliente', fieldName: 'name', type: 'text', initialWidth: 220 },
        { label: 'SOB', fieldName: 'sob', type: 'text', initialWidth: 100 },
        { label: 'Boutique', fieldName: 'boutique', type: 'text' },
        { label: 'Responsable', fieldName: 'owner', type: 'text' },
        { label: 'Último Contacto', fieldName: 'lastContact', type: 'text', 
            cellAttributes: { 
                class: { fieldName: 'lastContactClass' } 
            } 
        },
        { label: 'Monto Acum.', fieldName: 'totalTransacciones', type: 'currency', 
            typeAttributes: { currencyCode: 'MXN' } 
        },
        { type: 'action', typeAttributes: { rowActions: [
            { label: 'Contactar WhatsApp', name: 'contact_wa', iconName: 'utility:whatsapp' },
            { label: 'Enviar Email', name: 'contact_email', iconName: 'utility:email' },
            { label: 'Ver Ficha Cliente', name: 'view_details', iconName: 'utility:user' }
        ]}}
    ];

    async connectedCallback() {
        this.isLoading = true;
        await this.initComponent();
        this.isLoading = false;
    }

    async initComponent() {
        try {
            // 1. Cargar Contexto de Seguridad (Jerarquía)
            const context = await getInitialContext();
            this.userContext = context;

            // 2. Cargar Metadatos de Filtros
            const data = await getMetadataOptions();
            this.boutiqueOptions = data.boutiques;
            this.sobOptions = data.sobLevels;
            this.nacOptions = data.nacionalidades;
            this.mesOptions = data.meses;
            this.univOptions = data.universos;
            this.colOptions = data.colecciones;
            this.catOptions = data.categorias;
            this.metOptions = data.metales;
            this.pieOptions = data.piedras;
            this.famOptions = data.familias;
            this.ejeOptions = data.ejes;

            // 3. Auto-poblar si el rol es restringido (Gerente/Asesor)
            if(context.userBoutique) {
                this.filters.boutique = context.userBoutique;
                await this.updateVendedores(context.userBoutique);
            }
            if(context.fixedVendedor) {
                this.filters.vendedor = context.fixedVendedor;
            }

        } catch (error) {
            this.showToast('Error de Inicialización', 'No se pudieron validar los permisos de rol.', 'error');
        }
    }

    handleInputChange(event) {
        const field = event.target.name;
        const value = event.target.value;
        this.filters[field] = value;

        if (field === 'boutique') {
            this.updateVendedores(value);
        }
    }

    async updateVendedores(boutiqueValue) {
        try {
            this.vendedorOptions = await getVendedoresBySucursal({ boutique: boutiqueValue });
        } catch (error) {
            console.error('Error al cargar vendedores:', error);
        }
    }

    async handleSearch() {
        this.isLoading = true;
        try {
            const result = await segmentClients({ filters: this.filters });
            // Formatear resultados para la tabla (clases de color para último contacto)
            this.accounts = result.map(acc => ({
                ...acc,
                lastContactClass: acc.lastContact === 'Sin contacto' ? 'slds-text-color_error' : 'slds-text-color_success'
            }));
            
            this.showToast('Segmentación Exitosa', `${result.length} registros encontrados.`, 'success');
        } catch (error) {
            this.showToast('Error', error.body?.message || 'Error en la consulta.', 'error');
        } finally {
            this.isLoading = false;
        }
    }

    // --- GESTIÓN DE CONTACTO Y ACCIONES (VERSION 2.0) ---
    async handleRowAction(event) {
        const actionName = event.detail.action.name;
        const row = event.detail.row;

        switch (actionName) {
            case 'contact_wa':
                this.executeContact(row, 'WhatsApp');
                break;
            case 'contact_email':
                this.executeContact(row, 'Email');
                break;
            case 'view_details':
                this.navigateToRecord(row.id);
                break;
        }
    }

    async executeContact(row, method) {
        try {
            // 1. Registrar actividad en Salesforce de forma automática (OTB Task)
            await logContactActivity({ accountId: row.id, method: method });
            
            // 2. Abrir canal de comunicación
            if (method === 'WhatsApp') {
                if (row.whatsappLink) {
                    window.open(row.whatsappLink, '_blank');
                } else {
                    this.showToast('Atención', 'El cliente no tiene un teléfono válido.', 'warning');
                }
            } else if (method === 'Email') {
                this.openEmailComposer(row.id);
            }

            // Refrescar para actualizar la columna "Último Contacto"
            this.handleSearch(); 
        } catch (error) {
            this.showToast('Error', 'No se pudo registrar la gestión comercial.', 'error');
        }
    }

    openEmailComposer(recordId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__quickAction',
            attributes: { apiName: 'Global.SendEmail' },
            state: { recordId: recordId }
        });
    }

    navigateToRecord(recordId) {
        this[NavigationMixin.Navigate]({
            type: 'standard__recordPage',
            attributes: {
                recordId: recordId,
                actionName: 'view'
            }
        });
    }

    handleReset() {
        this.filters = { boutique: '', vendedor: '', nombre: '', sob: '' };
        if(this.userContext.userBoutique) this.filters.boutique = this.userContext.userBoutique;
        this.accounts = [];
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}