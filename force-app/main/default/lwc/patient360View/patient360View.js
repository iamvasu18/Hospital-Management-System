import { LightningElement, api, wire, track } from 'lwc';
import getPatientAppointments from '@salesforce/apex/Patient360Controller.getPatientAppointments';
import getPatientMedicalRecords from '@salesforce/apex/Patient360Controller.getPatientMedicalRecords';
import getPatientBilling from '@salesforce/apex/Patient360Controller.getPatientBilling';
import getPatientPrescriptions from '@salesforce/apex/Patient360Controller.getPatientPrescriptions';

const APPT_COLUMNS = [
  { label: 'Date', fieldName: 'Appointment_Date__c', type: 'date' },
  { label: 'Time', fieldName: 'Appointment_Time__c', type: 'text' },
  { label: 'Status', fieldName: 'Status__c', type: 'text' },
  { label: 'Consultation Type', fieldName: 'Consultation_Type__c', type: 'text' },
  { label: 'Doctor Name', fieldName: 'Doctor_Name', type: 'text' },
  { label: 'Notes', fieldName: 'Notes__c', type: 'text' }
];

const MED_COLUMNS = [
  { label: 'Diagnosis', fieldName: 'Diagnosis__c', type: 'text' },
  { label: 'Status', fieldName: 'Status__c', type: 'text' },
  { label: 'Prescription', fieldName: 'Prescription__c', type: 'text' },
  { label: 'Lab Results', fieldName: 'Lab_Results__c', type: 'text' },
  { label: 'Created Date', fieldName: 'CreatedDate', type: 'date' }
];

const BILL_COLUMNS = [
  { label: 'Total Charges', fieldName: 'Total_Charges__c', type: 'currency' },
  { label: 'Amount Paid', fieldName: 'Amount_Paid__c', type: 'currency' },
  { label: 'Outstanding', fieldName: 'Outstanding__c', type: 'currency' },
  { label: 'Payment Status', fieldName: 'Payment_Status__c', type: 'text', editable: true },
  { label: 'Created Date', fieldName: 'CreatedDate', type: 'date' }
];

const RX_COLUMNS = [
  { label: 'Medication List', fieldName: 'Medication_List__c', type: 'text' },
  { label: 'Status', fieldName: 'Status__c', type: 'text' },
  { label: 'Dispensed Date', fieldName: 'Dispensed_Date__c', type: 'date' },
  { label: 'Created Date', fieldName: 'CreatedDate', type: 'date' }
];

export default class Patient360View extends LightningElement {
  @api recordId;

  @track appointmentsLoaded = false;
  @track medicalLoaded = false;
  @track billingLoaded = false;
  @track prescriptionsLoaded = false;

  apptColumns = APPT_COLUMNS;
  medColumns = MED_COLUMNS;
  billColumns = BILL_COLUMNS;
  rxColumns = RX_COLUMNS;

  // ── Appointments Wire ────────────────────────────────────────────────────
  _apptResult;
  @wire(getPatientAppointments, { recordId: '$recordId' })
  wiredAppointments(result) {
    this._apptResult = result;
  }

  get apptIsLoading() { return !this._apptResult; }
  get apptRecords() {
    if (!this._apptResult || !this._apptResult.data) return null;
    return this._apptResult.data.map(row => ({
      ...row,
      Doctor_Name: row.Doctor__r ? row.Doctor__r.Name : ''
    }));
  }
  get apptError() {
    const e = this._apptResult && this._apptResult.error;
    if (!e) return null;
    return (e.body && e.body.message) || e.message || 'Unknown error loading appointments';
  }

  // ── Medical Records Wire ─────────────────────────────────────────────────
  _medResult;
  @wire(getPatientMedicalRecords, { recordId: '$recordId' })
  wiredMedicalRecords(result) {
    this._medResult = result;
  }

  get medIsLoading() { return !this._medResult; }
  get medRecords() {
    return this._medResult && this._medResult.data ? this._medResult.data : null;
  }
  get medError() {
    const e = this._medResult && this._medResult.error;
    if (!e) return null;
    return (e.body && e.body.message) || e.message || 'Unknown error loading medical records';
  }

  // ── Billing Wire ─────────────────────────────────────────────────────────
  _billResult;
  @wire(getPatientBilling, { recordId: '$recordId' })
  wiredBilling(result) {
    this._billResult = result;
  }

  get billIsLoading() { return !this._billResult; }
  get billRecords() {
    return this._billResult && this._billResult.data ? this._billResult.data : null;
  }
  get billError() {
    const e = this._billResult && this._billResult.error;
    if (!e) return null;
    return (e.body && e.body.message) || e.message || 'Unknown error loading billing';
  }

  // ── Prescriptions Wire ───────────────────────────────────────────────────
  _rxResult;
  @wire(getPatientPrescriptions, { recordId: '$recordId' })
  wiredPrescriptions(result) {
    this._rxResult = result;
  }

  get rxIsLoading() { return !this._rxResult; }
  get rxRecords() {
    return this._rxResult && this._rxResult.data ? this._rxResult.data : null;
  }
  get rxError() {
    const e = this._rxResult && this._rxResult.error;
    if (!e) return null;
    return (e.body && e.body.message) || e.message || 'Unknown error loading prescriptions';
  }

  // ── Lazy Load Tab Handlers ───────────────────────────────────────────────
  handleAppointmentsActive() {
    if (!this.appointmentsLoaded) this.appointmentsLoaded = true;
  }
  handleMedicalActive() {
    if (!this.medicalLoaded) this.medicalLoaded = true;
  }
  handleBillingActive() {
    if (!this.billingLoaded) this.billingLoaded = true;
  }
  handlePrescriptionsActive() {
    if (!this.prescriptionsLoaded) this.prescriptionsLoaded = true;
  }
}
