import { LightningElement, api, wire, track } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getWeeklySlots from '@salesforce/apex/DoctorSlotPickerController.getWeeklySlots';

// Time slots: 09:00 to 16:30 in 30-minute increments
const ALL_TIMES = [
  '09:00', '09:30', '10:00', '10:30', '11:00', '11:30',
  '12:00', '12:30', '13:00', '13:30', '14:00', '14:30',
  '15:00', '15:30', '16:00', '16:30'
];

const DAY_NAMES = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

/**
 * Parse an ISO date string (YYYY-MM-DD) and return a Date object
 * interpreted as local midnight (avoids UTC offset shifting the date).
 */
function parseLocalDate(isoString) {
  const [y, m, d] = isoString.split('-').map(Number);
  return new Date(y, m - 1, d);
}

/**
 * Format a Date as YYYY-MM-DD using local date parts.
 */
function toISOLocal(date) {
  const y = date.getFullYear();
  const m = String(date.getMonth() + 1).padStart(2, '0');
  const d = String(date.getDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

/**
 * Format a Date as a readable label, e.g. "Mon 14 Jul".
 */
function formatDayLabel(date) {
  return date.toLocaleDateString(undefined, { weekday: 'short', day: 'numeric', month: 'short' });
}

export default class DoctorSlotPicker extends LightningElement {
  /** Salesforce Id of the doctor/user record. */
  @api doctorId;

  /** ISO date string (YYYY-MM-DD) of the Monday that starts the displayed week. */
  @api currentWeekStart;

  /** The slot the user has selected: { date: 'YYYY-MM-DD', time: 'HH:MM' } */
  @track selectedSlot = null;

  // ── Wire (Pattern A) ────────────────────────────────────────────────────
  _wiredResult;

  @wire(getWeeklySlots, { doctorId: '$doctorId', weekStartDate: '$currentWeekStart' })
  wiredSlots(result) {
    this._wiredResult = result;
  }

  // ── Derived state getters ───────────────────────────────────────────────

  get isLoading() {
    return !this._wiredResult;
  }

  get errorMessage() {
    const e = this._wiredResult && this._wiredResult.error;
    if (!e) return null;
    return (e.body && e.body.message) || e.message || 'An unexpected error occurred loading slots.';
  }

  /**
   * Raw booked slot data from Apex.
   * Expected shape: [{ date: 'YYYY-MM-DD', time: 'HH:MM' }, ...]
   */
  get _bookedSlots() {
    return (this._wiredResult && this._wiredResult.data) || [];
  }

  get hasSlots() {
    return !this.isLoading && !this.errorMessage;
  }

  get showNoSlots() {
    return this.hasSlots && this._bookedSlots.length === 0 && !this.isLoading;
  }

  /** Build the Set of booked keys for O(1) lookup. */
  get _bookedSet() {
    const s = new Set();
    this._bookedSlots.forEach(slot => s.add(`${slot.date}|${slot.time}`));
    return s;
  }

  /** Monday of the current week as a Date object. */
  get _weekStartDate() {
    if (!this.currentWeekStart) return new Date();
    return parseLocalDate(this.currentWeekStart);
  }

  /** Human-readable week range label, e.g. "14 Jul – 18 Jul 2025". */
  get weekLabel() {
    const start = this._weekStartDate;
    const end = new Date(start);
    end.setDate(end.getDate() + 4); // Friday
    const opts = { day: 'numeric', month: 'short' };
    const endOpts = { day: 'numeric', month: 'short', year: 'numeric' };
    return `${start.toLocaleDateString(undefined, opts)} – ${end.toLocaleDateString(undefined, endOpts)}`;
  }

  /** Column descriptors for Mon–Fri headers. */
  get dayColumns() {
    const start = this._weekStartDate;
    return DAY_NAMES.map((name, i) => {
      const d = new Date(start);
      d.setDate(d.getDate() + i);
      return {
        key: `day-${i}`,
        name,
        date: d.toLocaleDateString(undefined, { day: 'numeric', month: 'short' })
      };
    });
  }

  /**
   * Builds the grid rows. Each row has a time label and five cells (Mon–Fri).
   * Each cell: { key, date (YYYY-MM-DD), time, booked (bool), cssClass }
   */
  get timeSlotRows() {
    const start = this._weekStartDate;
    const bookedSet = this._bookedSet;
    const selected = this.selectedSlot;

    return ALL_TIMES.map(time => ({
      time,
      cells: DAY_NAMES.map((_, i) => {
        const d = new Date(start);
        d.setDate(d.getDate() + i);
        const date = toISOLocal(d);
        const key = `${date}|${time}`;
        const booked = bookedSet.has(key);
        const isSelected = selected && selected.date === date && selected.time === time;

        let cssClass = 'slot-tile';
        if (booked) {
          cssClass += ' slot-booked';
        } else if (isSelected) {
          cssClass += ' slot-selected';
        } else {
          cssClass += ' slot-available';
        }

        return { key, date, time, booked, cssClass };
      })
    }));
  }

  get hasSelectedSlot() {
    return !!this.selectedSlot;
  }

  get selectedSlotLabel() {
    if (!this.selectedSlot) return '';
    const d = parseLocalDate(this.selectedSlot.date);
    const dateLabel = d.toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
    return `${dateLabel} at ${this.selectedSlot.time}`;
  }

  // ── Event handlers ──────────────────────────────────────────────────────

  handleSlotClick(event) {
    const tile = event.currentTarget;
    const date = tile.dataset.date;
    const time = tile.dataset.time;
    const booked = tile.dataset.booked === 'true';

    if (booked) {
      this.dispatchEvent(new ShowToastEvent({
        title: 'Slot Unavailable',
        message: `The slot on ${date} at ${time} is already booked. Please choose another.`,
        variant: 'warning'
      }));
      return;
    }

    this.selectedSlot = { date, time };

    this.dispatchEvent(new CustomEvent('slotselected', {
      detail: { date, time },
      bubbles: false,
      composed: false
    }));
  }

  handlePrevWeek() {
    this._shiftWeek(-7);
  }

  handleNextWeek() {
    this._shiftWeek(7);
  }

  // ── Private helpers ─────────────────────────────────────────────────────

  _shiftWeek(days) {
    const d = this._weekStartDate;
    d.setDate(d.getDate() + days);
    const newStart = toISOLocal(d);
    // Reset selected slot when navigating away from its week
    if (this.selectedSlot) {
      const sd = parseLocalDate(this.selectedSlot.date);
      const newEnd = new Date(d);
      newEnd.setDate(newEnd.getDate() + 4);
      if (sd < d || sd > newEnd) {
        this.selectedSlot = null;
      }
    }
    // Notify parent so it can update currentWeekStart via @api
    this.dispatchEvent(new CustomEvent('weekchange', {
      detail: { weekStart: newStart },
      bubbles: false,
      composed: false
    }));
  }
}
