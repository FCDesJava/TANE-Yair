import { LightningElement, track, api } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import savePreferences  from '@salesforce/apex/TanePreferenceController.savePreferences';
import searchClientData from '@salesforce/apex/TanePreferenceController.searchClientData';
import checkDuplicateExists from '@salesforce/apex/TanePreferenceController.checkDuplicateExists';

// Mapa de pasos del wizard:
// 1 Perfil | 2 Datos Fiscales | 3 Comunicación | 4 Intereses | 5 Privacidad | 6 Éxito
const STEP_PROFILE       = 1;
const STEP_FISCAL        = 2;
const STEP_COMMUNICATION = 3;
const STEP_INTERESTS     = 4;
const STEP_PRIVACY       = 5;
const STEP_SUCCESS       = 6;

export default class TanePreferenceCenter extends LightningElement {

    @api logoExists = false;

    @track currentStep   = STEP_PROFILE;
    @track previousStep  = STEP_PROFILE;
    @track unlockedSteps = [STEP_PROFILE];
    @track transactionId = '';
    @track isSubmitted   = false;
    @track canvasSigned  = false;
    @track isSearching   = false; 
    @track searchTerm    = '';

    @track preferences = {
        recordId:        '', 
        firstName:       '',
        lastName:        '',
        phone:           '',
        lada:            '',
        email:           '',
        ageRange:        '',
        birthday:        null,
        anniversary:     null,
        storePref:       '',
        ringSize:        '',
        chEmail:         true,
        chWA:            true,
        chPhone:         false,
        chSMS:           false,
        contactTime:     'Indistinto',
        contactFreq:     'Mensual',
        intPlata:        false,
        intOro:          false,
        intObjetos:      false,
        intEdiciones:    false,
        intRegalos:      false,
        intBoda:         false,
        occAutoregalo:   false,
        occRegalo:       false,
        occInversion:    false,
        occOcasion:      false,
        privacyAccepted: false,
        signatureBase64: '',
        notes:           '',

        // ─── Perfil: Título / Sexo ───
        salutation:      '',
        sexo:            '',

        // ─── Datos Fiscales / VENTANE ───
        apellidoMaterno: '',
        rfc:             '',
        street:          '',
        numExt:          '',
        numInt:          '',
        colonia:         '',
        delegacion:      '',
        postalCode:      '',
        state:           '',
        country:         'México',
        nacionalidad:    'Mexicana'
    };

    get sucursalOptions() {
        return [
            { label: 'Almacén Central', value: 'Almacén Central' },
            { label: 'El Palacio De Hierro Guadalajara', value: 'El Palacio De Hierro Guadalajara' },
            { label: 'El Palacio De Hierro Acapulco', value: 'El Palacio De Hierro Acapulco' },
            { label: 'El Palacio De Hierro Coyoacan', value: 'El Palacio De Hierro Coyoacan' },
            { label: 'El Palacio De Hierro Monterrey', value: 'El Palacio De Hierro Monterrey' },
            { label: 'Four Seasons', value: 'Four Seasons' },
            { label: 'El Palacio De Hierro Puebla', value: 'El Palacio De Hierro Puebla' },
            { label: 'San Angel', value: 'San Angel' },
            { label: 'El Palacio De Hierro Satelite', value: 'El Palacio De Hierro Satelite' },
            { label: 'Presidente Intercontinental', value: 'Presidente Intercontinental' },
            { label: 'Presidente Masaryk', value: 'Presidente Masaryk' },
            { label: 'El Palacio De Hierro Polanco', value: 'El Palacio De Hierro Polanco' },
            { label: 'Camino Real', value: 'Camino Real' },
            { label: 'Perisur', value: 'Perisur' },
            { label: 'Santa Fe', value: 'Santa Fe' },
            { label: 'Gda. Presidente Intercontinental', value: 'Gda. Presidente Intercontinental' },
            { label: 'El Palacio De Hierro Acoxpa', value: 'El Palacio De Hierro Acoxpa' },
            { label: 'El Palacio De Hierro Cancun', value: 'El Palacio De Hierro Cancun' },
            { label: 'El Palacio De Hierro Durango', value: 'El Palacio De Hierro Durango' },
            { label: 'El Palacio De Hierro Antara', value: 'El Palacio De Hierro Antara' },
            { label: 'El Palacio De Hierro Santa Fe', value: 'El Palacio De Hierro Santa Fe' },
            { label: 'Monterrey', value: 'Monterrey' },
            { label: 'El Palacio De Hierro Interlomas', value: 'El Palacio De Hierro Interlomas' },
            { label: 'El Palacio De Hierro Perisur', value: 'El Palacio De Hierro Perisur' },
            { label: 'El Palacio De Hierro Villahermosa', value: 'El Palacio De Hierro Villahermosa' },
            { label: 'El Palacio De Hierro Casa Santa Fe', value: 'El Palacio De Hierro Casa Santa Fe' },
            { label: 'El Palacio De Hierro Centro', value: 'El Palacio De Hierro Centro' },
            { label: 'El Palacio De Hierro Queretaro', value: 'El Palacio De Hierro Queretaro' },
            { label: 'Ventas Corporativas', value: 'Ventas Corporativas' },
            { label: 'Ventas Internacionales', value: 'Ventas Internacionales' },
            { label: 'El Palacio De Hierro Ecommerce', value: 'El Palacio De Hierro Ecommerce' },
            { label: 'Composturas', value: 'Composturas' },
            { label: 'Artz Pedregal', value: 'Artz Pedregal' },
            { label: 'Angelopolis', value: 'Angelopolis' },
            { label: 'Airstream', value: 'Airstream' },
            { label: 'Discontinuados', value: 'Discontinuados' },
            { label: 'El Palacio De Hierro Veracruz', value: 'El Palacio De Hierro Veracruz' },
            { label: 'tane.mx eCommerce', value: 'tane.mx eCommerce' },
            { label: 'El Palacio De Hierro Mitikah', value: 'El Palacio De Hierro Mitikah' },
            { label: 'El Palacio de Hierro León', value: 'El Palacio de Hierro León' },
            { label: 'Casa Palacio Antara', value: 'Casa Palacio Antara' },
            { label: 'Pop-Up', value: 'Pop-Up' },
            { label: 'tane.com eCommerce', value: 'tane.com eCommerce' },
            { label: 'Farfetch MX', value: 'Farfetch MX' },
            { label: 'Marketplaces US', value: 'Marketplaces US' },
            { label: 'Farfecth Global', value: 'Farfecth Global' },
            { label: 'Ventas Especiales Interco', value: 'Ventas Especiales Interco' },
            { label: 'Trofeos BAL/GNP/UNAM', value: 'Trofeos BAL/GNP/UNAM' },
            { label: 'Embajadora', value: 'Embajadora' }
        ];
    }

    ringSizes = Array.from({ length: 17 }, (_, i) => {
        const val = String(40 + (i * 5));
        return { label: val, value: val };
    });

    canvas               = null;
    ctx                  = null;
    isDrawing            = false;
    isFontLoaded         = false;
    isCanvasInitialized  = false;

    get steps() {
        return [
            { id: STEP_PROFILE,       name: 'Perfil',         badge: '',         className: this._tabClass(STEP_PROFILE) },
            { id: STEP_FISCAL,        name: 'Datos Fiscales', badge: 'VENTANE',  className: this._tabClass(STEP_FISCAL) },
            { id: STEP_COMMUNICATION, name: 'Comunicación',   badge: 'Opcional', className: this._tabClass(STEP_COMMUNICATION) },
            { id: STEP_INTERESTS,     name: 'Intereses',      badge: 'Opcional', className: this._tabClass(STEP_INTERESTS) },
            { id: STEP_PRIVACY,       name: 'Privacidad',     badge: 'Cierre',   className: this._tabClass(STEP_PRIVACY) }
        ];
    }

    _tabClass(stepId) {
        if (this.currentStep === stepId)         return 'step-tab active';
        if (this.unlockedSteps.includes(stepId)) return 'step-tab done';
        return 'step-tab locked';
    }

    renderedCallback() {
        if (!this.isFontLoaded) {
            const style = document.createElement('style');
            style.innerText = `@import url('https://fonts.googleapis.com/css2?family=Cormorant+Garamond:ital,wght@0,300;0,400;0,600;1,300;1,400;1,600&family=Jost:wght@200;300;400;500;600&display=swap');`;
            document.head.appendChild(style);
            this.isFontLoaded = true;
        }

        if (this.currentStep === STEP_PRIVACY && !this.isSubmitted && !this.isCanvasInitialized) {
            const canvasEl = this.template.querySelector('.sig-canvas');
            if (canvasEl) {
                this._initCanvas();
            }
        }
    }

    clearForm() {
        this.searchTerm = '';
        this.currentStep = STEP_PROFILE;
        this.unlockedSteps = [STEP_PROFILE];
        this.isSubmitted = false;
        this.transactionId = '';
        
        this.preferences = {
            recordId: '', firstName: '', lastName: '', phone: '', lada: '',
            email: '', ageRange: '', birthday: null, anniversary: null,
            storePref: '', ringSize: '', chEmail: true, chWA: true,
            chPhone: false, chSMS: false, contactTime: 'Indistinto',
            contactFreq: 'Mensual', intPlata: false, intOro: false,
            intObjetos: false, intEdiciones: false, intRegalos: false,
            intBoda: false, occAutoregalo: false, occRegalo: false,
            occInversion: false, occOcasion: false, privacyAccepted: false,
            signatureBase64: '', notes: '',
            salutation: '', sexo: '',
            apellidoMaterno: '', rfc: '',
            street: '', numExt: '', numInt: '', colonia: '', delegacion: '',
            postalCode: '', state: '', country: 'México', nacionalidad: 'Mexicana'
        };
        
        this.clearSignature();
        this._showToast('Formulario limpio. Listo para una nueva captura.', 'info');
        window.scrollTo({ top: 0, behavior: 'smooth' });
    }

    handleSearchInput(event) {
        this.searchTerm = event.target.value;
    }

    get privacyNoticeUrl() {
        return 'https://www.tane.com/aviso-de-privacidad'; // TODO: reemplazar con la URL final / Static Resource
    }

    get termsUrl() {
        return 'https://www.tane.com/terminos-y-condiciones'; // TODO: reemplazar con la URL final / Static Resource
    }

    executeSearch() {
        const term = (this.searchTerm || '').trim();
        if (!term) {
            this._showToast('Ingrese un ID VENTANE, correo o teléfono para buscar.', 'warning');
            return;
        }

        this.isSearching = true;

        searchClientData({ searchTerm: term })
            .then(result => {
                this.isSearching = false;
                if (result) {
                    this._showToast('Cliente encontrado. Datos cargados exitosamente.', 'success');
                    this.preferences = {
                        ...this.preferences,
                        recordId:     result.Id                   || '', 
                        firstName:    result.FirstName            || '',
                        lastName:     result.LastName             || '',
                        email:        result.PersonEmail          || '',
                        phone:        result.Phone                || '',
                        lada:         result.Lada__c              || '',
                        ageRange:     result.Age_Range__c         || '',
                        storePref:    result.Preferred_Sucursal__c|| '',
                        ringSize:     result.Ring_Size__c         || '',
                        chWA:         result.OptIn_Whatsapp__c    || false,
                        chPhone:      result.OptIn_Phone__c       || false,
                        chSMS:        result.OptIn_SMS__c         || false,
                        contactTime:  result.Contact_Time_Pref__c || 'Indistinto',
                        contactFreq:  result.Contact_Frenquency__c|| 'Mensual',
                        intPlata:     result.Interest_Silver__c   || false,
                        intOro:       result.Interest_Gold__c     || false,
                        intObjetos:   result.Interest_Art_Home__c || false,
                        intEdiciones: result.Interest_Editions__c || false,
                        intRegalos:   result.Interest_Gifts__c    || false,
                        occAutoregalo:result.Occasion_SelfGift__c || false,
                        occRegalo:    result.Occasion_Gift__c     || false,
                        occInversion: result.Occasion_Investment__c|| false,
                        occOcasion:   result.Occasion_Special__c  || false,
                        notes:        result.Boutique_Notes__c    || '',

                        // ─── Perfil: Título / Sexo ───
                        salutation:      result.Salutation           || '',
                        sexo:            result.Sexo__c              || '',

                        // ─── Datos Fiscales / VENTANE ───
                        apellidoMaterno: result.Apellido_Materno__c  || '',
                        rfc:             result.RFC__c               || '',
                        street:          result.BillingStreet        || '',
                        numExt:          result.Numero_Exterior__c   || '',
                        numInt:          result.Numero_Interior__c   || '',
                        colonia:         result.Colonia__c           || '',
                        delegacion:      result.Delegacion__c        || '',
                        postalCode:      result.BillingPostalCode    || '',
                        state:           result.BillingState         || '',
                        country:         result.BillingCountry       || 'México',
                        nacionalidad:    result.Nacionalidad__c      || 'Mexicana'
                    };
                } else {
                    this._showToast('Sin resultados. Proceda a llenarlo como un registro nuevo.', 'info');
                    this.preferences = { ...this.preferences, recordId: '' };
                }
            })
            .catch(error => {
                this.isSearching = false;
                console.error('[TANE] Error búsqueda:', error);
                this._showToast('Error al buscar en la base de datos.', 'error');
            });
    }

    goToStep(n) {
        this.previousStep = this.currentStep;
        this.currentStep  = n;
        if (!this.unlockedSteps.includes(n)) {
            this.unlockedSteps = [...this.unlockedSteps, n];
        }
        if (n === STEP_PRIVACY) this.isCanvasInitialized = false;
    }

    async nextStep() { 
        if (this.currentStep === STEP_PROFILE) {
            const isValid = await this._validateIdentityAsync();
            if (!isValid) return;
        }
        if (this.currentStep < STEP_PRIVACY) this.goToStep(this.currentStep + 1); 
    }
    
    prevStep() { 
        if (this.currentStep > STEP_PROFILE) this.goToStep(this.currentStep - 1); 
    }
    
    async skipToPrivacy() { 
        if (this.currentStep === STEP_PROFILE) {
            const isValid = await this._validateIdentityAsync();
            if (!isValid) return;
        }
        this.goToStep(STEP_PRIVACY); 
    }
    
    backFromPrivacy() { 
        this.goToStep(this.previousStep < STEP_PRIVACY ? this.previousStep : STEP_INTERESTS); 
    }

    async handleStepClick(e) {
        const step = parseInt(e.currentTarget.dataset.step, 10);
        if (this.currentStep === STEP_PROFILE && step > STEP_PROFILE) {
            const isValid = await this._validateIdentityAsync();
            if (!isValid) return;
        }
        if (this.unlockedSteps.includes(step)) this.goToStep(step);
    }

    async _validateIdentityAsync() {
        if (!this._validateStep1()) return false;

        if (!this.preferences.recordId) {
            try {
                this.isSearching = true; 
                const exists = await checkDuplicateExists({ 
                    email: this.preferences.email, 
                    phone: this.preferences.phone 
                });
                this.isSearching = false;

                if (exists) {
                    this._showToast('El correo y/o teléfono ya existen en la base de datos. Use la búsqueda superior para cargar el perfil.', 'warning');
                    return false; 
                }
            } catch (error) {
                this.isSearching = false;
                console.error('[TANE] Error en resolución de identidad:', error);
                this._showToast('Error al verificar identidad. Intente de nuevo.', 'error');
                return false;
            }
        }
        return true;
    }

    _validateStep1() {
        const fName = (this.preferences.firstName || '').trim();
        const lName = (this.preferences.lastName  || '').trim();
        const mail  = (this.preferences.email     || '').trim();

        if (!fName || !lName || !mail) {
            this._showToast('Nombre, Apellidos y Correo son requeridos para continuar.', 'warning');
            return false;
        }
        if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(mail)) {
            this._showToast('El formato del Correo Electrónico es inválido.', 'warning');
            return false;
        }
        return true;
    }

    handleInputChange(event) {
        const fieldId = event.currentTarget.dataset.id || event.currentTarget.name;
        if (!fieldId) return;
        const value = event.currentTarget.type === 'checkbox'
            ? event.currentTarget.checked
            : event.currentTarget.value;
        this.preferences = { ...this.preferences, [fieldId]: value };
    }

    handleAgeSelect(e) {
        this.preferences = { ...this.preferences, ageRange: e.currentTarget.dataset.val };
    }

    handleToggleInterest(e) {
        const id = e.currentTarget.dataset.id;
        if (!id) return;
        this.preferences = { ...this.preferences, [id]: !this.preferences[id] };
    }

    togglePrivacy() {
        this.preferences = { ...this.preferences, privacyAccepted: !this.preferences.privacyAccepted };
    }

    _initCanvas() {
        const canvasEl = this.template.querySelector('.sig-canvas');
        if (!canvasEl) return;
        this.canvas        = canvasEl;
        this.ctx           = this.canvas.getContext('2d');
        this.canvas.width  = this.canvas.parentElement?.clientWidth || 600;
        this.canvas.height = 130;
        this.ctx.strokeStyle = '#1C1712';
        this.ctx.lineWidth   = 1.8;
        this.ctx.lineCap     = 'round';
        this.ctx.lineJoin    = 'round';
        
        this.ctx.fillStyle = '#FFFFFF';
        this.ctx.fillRect(0, 0, this.canvas.width, this.canvas.height);

        this.canvas.addEventListener('mousedown',  this._startDrawing.bind(this));
        this.canvas.addEventListener('mousemove',  this._draw.bind(this));
        this.canvas.addEventListener('mouseup',    this._stopDrawing.bind(this));
        this.canvas.addEventListener('mouseleave', this._stopDrawing.bind(this));
        this.canvas.addEventListener('touchstart', this._startDrawing.bind(this), { passive: false });
        this.canvas.addEventListener('touchmove',  this._draw.bind(this),         { passive: false });
        this.canvas.addEventListener('touchend',   this._stopDrawing.bind(this));
        this.isCanvasInitialized = true;
    }

    _startDrawing(e) {
        e.preventDefault();
        this.isDrawing    = true;
        this.canvasSigned = true;
        const pos = this._getPos(e);
        this.ctx.beginPath();
        this.ctx.moveTo(pos.x, pos.y);
    }

    _draw(e) {
        if (!this.isDrawing) return;
        e.preventDefault();
        const pos = this._getPos(e);
        this.ctx.lineTo(pos.x, pos.y);
        this.ctx.stroke();
    }

    _stopDrawing() { this.isDrawing = false; }

    _getPos(e) {
        const rect    = this.canvas.getBoundingClientRect();
        const clientX = e.touches ? e.touches[0].clientX : e.clientX;
        const clientY = e.touches ? e.touches[0].clientY : e.clientY;
        return { x: clientX - rect.left, y: clientY - rect.top };
    }

    clearSignature() {
        if (!this.canvas) return;
        this.ctx.fillStyle = '#FFFFFF';
        this.ctx.fillRect(0, 0, this.canvas.width, this.canvas.height);
        this.canvasSigned = false;
        this.preferences  = { ...this.preferences, signatureBase64: '' };
    }

    handleSubmit() {
        if (!this.preferences.privacyAccepted) {
            this._showToast('Acepte el Aviso de Privacidad para continuar.', 'warning');
            return;
        }

        let sigBase64 = '';
        if (this.canvasSigned && this.canvas) {
            sigBase64 = this.canvas.toDataURL('image/jpeg', 0.9);
        }

        const payload = { ...this.preferences, signatureBase64: sigBase64 };

        savePreferences({ payloadJson: JSON.stringify(payload) })
            .then(result => {
                this.transactionId = result;
                this.isSubmitted = true;
                this.currentStep = STEP_SUCCESS;
                window.scrollTo({ top: 0, behavior: 'smooth' });
            })
            .catch(error => {
                console.error('[TANE] Error persistencia:', error);
                const msg = error?.body?.message || 'Error de conexión. Intente de nuevo.';
                this._showToast(msg, 'error');
            });
    }

    _showToast(message, variant = 'warning') {
        this.dispatchEvent(new ShowToastEvent({
            title:   variant === 'error' ? 'Error del Sistema' : 'Notificación',
            message: message,
            variant: variant
        }));
    }

    get isNoStoreSelected()    { return !this.preferences.storePref; }
    get isNoRingSizeSelected() { return !this.preferences.ringSize;  }
    get panel1Class()  { return `panel ${this.currentStep === STEP_PROFILE       ? 'active' : ''}`; }
    get panel2Class()  { return `panel ${this.currentStep === STEP_FISCAL        ? 'active' : ''}`; }
    get panel3Class()  { return `panel ${this.currentStep === STEP_COMMUNICATION ? 'active' : ''}`; }
    get panel4Class()  { return `panel ${this.currentStep === STEP_INTERESTS     ? 'active' : ''}`; }
    get panel5Class()  { return `panel ${this.currentStep === STEP_PRIVACY && !this.isSubmitted ? 'active' : ''}`; }
    get successClass() { return `success-screen ${this.currentStep === STEP_SUCCESS ? 'active' : ''}`; }
    get privacyVisualClass() { return `privacy-checkbox-wrap${this.preferences.privacyAccepted ? ' checked' : ''}`; }
    get placeholderClass() { return `sig-placeholder${this.canvasSigned ? ' hidden' : ''}`; }

    get ageClass() {
        const a = this.preferences.ageRange;
        return {
            range18_29:   `age-btn${a === '18-29' ? ' selected' : ''}`,
            range30_39:   `age-btn${a === '30-39' ? ' selected' : ''}`,
            range40_49:   `age-btn${a === '40-49' ? ' selected' : ''}`,
            range50_64:   `age-btn${a === '50-64' ? ' selected' : ''}`,
            range65_plus: `age-btn${a === '65+'   ? ' selected' : ''}`
        };
    }

    get chClass() {
        return {
            email: `toggle-row${this.preferences.chEmail ? ' opted' : ''}`,
            wa:    `toggle-row${this.preferences.chWA    ? ' opted' : ''}`,
            phone: `toggle-row${this.preferences.chPhone ? ' opted' : ''}`,
            sms:   `toggle-row${this.preferences.chSMS   ? ' opted' : ''}`
        };
    }

    get intClass() {
        return {
            plata:     `check-card${this.preferences.intPlata     ? ' checked-card-active' : ''}`,
            oro:       `check-card${this.preferences.intOro       ? ' checked-card-active' : ''}`,
            objetos:   `check-card${this.preferences.intObjetos   ? ' checked-card-active' : ''}`,
            ediciones: `check-card${this.preferences.intEdiciones ? ' checked-card-active' : ''}`,
            regalos:   `check-card${this.preferences.intRegalos   ? ' checked-card-active' : ''}`,
            boda:      `check-card${this.preferences.intBoda      ? ' checked-card-active' : ''}`
        };
    }

    get occClass() {
        return {
            autoregalo: `check-card${this.preferences.occAutoregalo ? ' checked-card-active' : ''}`,
            regalo:     `check-card${this.preferences.occRegalo     ? ' checked-card-active' : ''}`,
            inversion:  `check-card${this.preferences.occInversion  ? ' checked-card-active' : ''}`,
            ocasion:    `check-card${this.preferences.occOcasion    ? ' checked-card-active' : ''}`
        };
    }

    get searchBtnLabel() { return this.isSearching ? 'Buscando...' : 'Buscar'; }
    get isSearchDisabled() { return this.isSearching; }
}