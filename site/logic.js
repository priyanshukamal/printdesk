(function(root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else root.PrintDesk = api;
})(typeof globalThis !== 'undefined' ? globalThis : this, function() {
  'use strict';
  const categories = ['Training notes', 'Assignment', 'Report', 'Other'];
  // Fictional demo rates in INR per page. No payments are collected.
  const rates = Object.freeze({Monochrome: 2, Colour: 8});
  const printModes = Object.keys(rates);
  const isMode = mode => typeof mode === 'string' && Object.prototype.hasOwnProperty.call(rates, mode);
  // Returns null for V1 records (or damaged data) so the UI can show "Not priced".
  function pricing(record) {
    if (!record || !isMode(record.printMode) || !Number.isInteger(record.pages) || record.pages < 1) return null;
    const rate = rates[record.printMode];
    return {printMode: record.printMode, rate, charge: record.pages * rate};
  }
  function register(records, input, id, now = new Date().toISOString()) {
    const job = typeof input.job === 'string' ? input.job.trim().toUpperCase() : '';
    const pagesText = typeof input.pages === 'number' ? String(input.pages) : typeof input.pages === 'string' ? input.pages.trim() : '';
    const pages = Number(pagesText);
    if (!/^PD-\d{3,6}$/.test(job)) throw Error('Enter PD- followed by 3 to 6 digits.');
    if (!categories.includes(input.category)) throw Error('Select a valid document category.');
    if (!/^\d+$/.test(pagesText) || !Number.isInteger(pages) || pages < 1 || pages > 500) throw Error('Enter a whole page count between 1 and 500.');
    if (!isMode(input.printMode)) throw Error('Select a print mode: Monochrome or Colour.');
    if (!id || records.some(r => r.id === id)) throw Error('Missing or duplicate record ID.');
    if (records.some(r => r.job === job)) throw Error('This job ID is already registered.');
    if (Number.isNaN(Date.parse(now))) throw Error('Invalid request timestamp.');
    return [...records, {id, job, category:input.category, pages, printMode:input.printMode, createdAt:now, status:'pending'}];
  }
  function complete(records, id, now = new Date().toISOString()) {
    if (!records.some(r => r.id === id && r.status === 'pending')) throw Error('Pending job not found.');
    if (Number.isNaN(Date.parse(now))) throw Error('Invalid completion timestamp.');
    return records.map(r => r.id === id ? {...r, status:'completed', completedAt:now} : r);
  }
  const filter = (records, status) => records.filter(r => status === 'all' || r.status === status);
  const totals = records => ({
    total: records.length,
    pending: records.filter(r => r.status === 'pending').length,
    completed: records.filter(r => r.status === 'completed').length,
    pages: records.reduce((sum,r) => sum + r.pages,0)
  });
  return {categories, rates, printModes, pricing, register, complete, filter, totals};
});
