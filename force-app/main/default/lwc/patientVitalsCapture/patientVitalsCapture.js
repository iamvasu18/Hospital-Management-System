import { LightningElement, api, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getExistingMedicalRecord from '@salesforce/apex/PatientVitalsController.getExistingMedicalRecord';
import saveMedicalRecord from '@salesforce/apex/PatientVitalsController.saveMedicalRecord';
import getPatientPhone from '@salesforce/apex/PatientVitalsController.getPatientPhone';
import updatePatientPhone from '@salesforce/apex/PatientVitalsController.updatePatientPhone';

const STATUS_OPTIONS = [
  { label: 'Draft', value: 'Draft' },
  { label: 'In Progress', value: 'In_Progress' },
  { label: 'Completed', value: 'Completed' },
  { label: 'Reviewed', value: 'Reviewed' },
  { label: 'Archived', value: 'Archived' }
];

export default class PatientVitalsCapture extends LightningElement {
  @api appointmentId;

  // Wire handler state — vitals
  _wiredResult;
  diagnosis = '';
  prescription = '';
  labResults = '';
  treatmentHistory = '';
  recordStatus = 'Draft';
  existingRecordId = null;

  // Wire handler state — phone
  _wiredPhone;
  phoneNumber = '';

  // UI state
  isSaving = false;
  wireError = null;

  get statusOptions() {
    return STATUS_OPTIONS;
  }

  // Wire adapter (Pattern A) — existing medical record
  @wire(getExistingMedicalRecord, { appointmentId: '$appointmentId' })
  wiredRecord(result) {
    this._wiredResult = result;
    if (result.data) {
      const rec = result.data;
      this.diagnosis = rec.Diagnosis__c || '';
      this.prescription = rec.Prescription__c || '';
      this.labResults = rec.Lab_Results__c || '';
      this.treatmentHistory = rec.Treatment_History__c || '';
      this.recordStatus = rec.Status__c || 'Draft';
      this.existingRecordId = rec.Id || null;
      this.wireError = null;
    } else if (result.error) {
      this.wireError = (result.error.body && result.error.body.message)
        || result.error.message
        || 'Failed to load existing medical record.';
      this.existingRecordId = null;
    }
  }

  // Wire adapter (Pattern A) — patient phone
  @wire(getPatientPhone, { appointmentId: '$appointmentId' })
  wiredPhone(result) {
    this._wiredPhone = result;
    if (result.data) {
      this.phoneNumber = result.data || '';
    } else if (result.error) {
      // Non-fatal: phone load failure doesn't block the form
      this.phoneNumber = '';
    }
  }

  // True while _wiredResult is still undefined (never resolved yet)
  get isLoading() {
    return !this._wiredResult;
  }

  // True once wire has resolved without error
  get isReady() {
    return !!this._wiredResult && !this.wireError;
  }

  // Field change handlers
  handleDiagnosisChange(event) {
    this.diagnosis = event.target.value;
  }

  handlePrescriptionChange(event) {
    this.prescription = event.target.value;
  }

  handleLabResultsChange(event) {
    this.labResults = event.target.value;
  }

  handleTreatmentHistoryChange(event) {
    this.treatmentHistory = event.target.value;
  }

  handleStatusChange(event) {
    this.recordStatus = event.detail.value;
  }

  handlePhoneChange(event) {
    this.phoneNumber = event.target.value;
  }

  async handleSave() {
    this.isSaving = true;
    try {
      await saveMedicalRecord({
        appointmentId: this.appointmentId,
        existingRecordId: this.existingRecordId,
        diagnosis: this.diagnosis,
        prescription: this.prescription,
        labResults: this.labResults,
        treatmentHistory: this.treatmentHistory,
        recordStatus: this.recordStatus
      });
      await updatePatientPhone({
        appointmentId: this.appointmentId,
        phoneNumber: this.phoneNumber
      });
      this.dispatchEvent(
        new ShowToastEvent({
          title: 'Success',
          message: 'Patient vitals saved successfully.',
          variant: 'success'
        })
      );
    } catch (error) {
      const msg = (error.body && error.body.message)
        || error.message
        || 'An unexpected error occurred while saving.';
      this.dispatchEvent(
        new ShowToastEvent({
          title: 'Save Failed',
          message: msg,
          variant: 'error',
          mode: 'sticky'
        })
      );
    } finally {
      this.isSaving = false;
    }
  }
}
