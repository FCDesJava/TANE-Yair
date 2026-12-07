import { LightningElement, wire, track } from 'lwc';
import getEphPolancoData from '@salesforce/apex/ForecastController.getEphPolancoData';
import guardarCierreEPH from '@salesforce/apex/ForecastController.guardarCierreEPH';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class ForecastModule extends LightningElement {
    @track isReadonly = true;
    @track formData = {
        plata: null,
        plataOtros: null,
        diamantes: null,
        oro: null,
        orfebreria: null,
        situacionActual: ''
    };
    @track staticData;

    @wire(getEphPolancoData)
    wiredData({ error, data }) {
        if (data) {
            this.staticData = data;
        } else if (error) {
            console.error('Error fetching EPH Data:', error);
        }
    }

    // Calcula el total del Forecast en tiempo real
    get totalForecast() {
        const p = parseFloat(this.formData.plata) || 0;
        const po = parseFloat(this.formData.plataOtros) || 0;
        const d = parseFloat(this.formData.diamantes) || 0;
        const o = parseFloat(this.formData.oro) || 0;
        const orf = parseFloat(this.formData.orfebreria) || 0;
        return p + po + d + o + orf;
    }

    handleEdit() {
        this.isReadonly = false;
    }

    handleSave() {
        this.isReadonly = true;
        // Solo bloquea la vista, el envío real a BI es con el botón de Cierre
    }

    handleForecastChange(event) {
        const field = event.target.dataset.id;
        this.formData[field] = event.target.value;
    }

    handleContextChange(event) {
        this.formData.situacionActual = event.target.value;
    }

    handleCierreFinal() {
        const payload = JSON.stringify(this.formData);
        
        guardarCierreEPH({ payloadJson: payload })
            .then(() => {
                this.dispatchEvent(new ShowToastEvent({
                    title: 'Cierre Exitoso',
                    message: 'El Forecast y la Situación Actual se han reportado a BI.',
                    variant: 'success'
                }));
                this.isReadonly = true;
            })
            .catch(error => {
                console.error('Error al enviar cierre:', error);
            });
    }
}