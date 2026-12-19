/* Academic Periods and Leadership UI. Uses authenticated teacher RPCs only. */
let academicPeriodRows = [];
let selectedAcademicPeriodId = '';
let selectedAcademicPeriodClassId = '';
let selectedPeriodLeadershipSummary = null;
let academicPeriodRequestNumber = 0;

function academicPeriodStatus(message, isError) {
  const el = document.getElementById('academicPeriodStatus');
  if (!el) return;
  el.textContent = message || '';
  el.style.display = message ? 'block' : 'none';
  el.style.background = isError ? '#fff0f0' : '#eef7ff';
  el.style.borderColor = isError ? '#e6bcbc' : '#c8def4';
}

function syncAcademicPeriodClassSelect() {
  const el = document.getElementById('academicPeriodClassSelect');
  if (!el) return '';
  const previous = el.value || selectedAcademicPeriodClassId;
  const classes = Array.isArray(cloudClasses) ? cloudClasses : [];
  el.innerHTML = classes.map(c => '<option value="' + esc(c.id) + '">' + esc(c.name) + '</option>').join('');
  const preferred = classes.some(c => c.id === previous) ? previous : (current()?.id || classes[0]?.id || '');
  if (preferred) el.value = preferred;
  selectedAcademicPeriodClassId = preferred;
  el.onchange = () => {
    selectedAcademicPeriodClassId = el.value;
    selectedAcademicPeriodId = '';
    selectedPeriodLeadershipSummary = null;
    loadAcademicPeriods();
  };
  return preferred;
}

async function loadAcademicPeriods() {
  const list = document.getElementById('academicPeriodList');
  const detail = document.getElementById('academicPeriodDetail');
  if (!authSession) {
    academicPeriodStatus('Sign in as a teacher to manage academic periods and leadership.', true);
    if (list) list.innerHTML = '<div class="empty">Teacher sign-in required.</div>';
    if (detail) detail.innerHTML = '';
    return;
  }
  const classId = syncAcademicPeriodClassSelect();
  if (!classId) {
    academicPeriodStatus('Create or select an active class first.', true);
    if (list) list.innerHTML = '<div class="empty">No active classes are available.</div>';
    if (detail) detail.innerHTML = '';
    return;
  }
  const requestNumber = ++academicPeriodRequestNumber;
  academicPeriodStatus('Loading academic periods...', false);
  if (list) list.innerHTML = '<div class="notice">Loading periods...</div>';
  if (detail) detail.innerHTML = '';
  const result = await supabaseClient.rpc('teacher_list_class_academic_periods', { p_class_id: classId });
  if (requestNumber !== academicPeriodRequestNumber) return;
  if (result.error) {
    academicPeriodRows = [];
    selectedPeriodLeadershipSummary = null;
    academicPeriodStatus('Academic periods could not be loaded: ' + result.error.message, true);
    if (list) list.innerHTML = '<div class="empty">Unable to load periods.</div>';
    return;
  }
  academicPeriodRows = result.data || [];
  if (!academicPeriodRows.some(p => p.id === selectedAcademicPeriodId)) {
    const preferred = academicPeriodRows.find(p => p.is_active) || academicPeriodRows[0];
    selectedAcademicPeriodId = preferred?.id || '';
  }
  academicPeriodStatus(
    academicPeriodRows.length
      ? academicPeriodRows.length + ' academic period(s) loaded. Scores and leadership are scoped to the selected period.'
      : 'No academic periods exist for this class yet.',
    false
  );
  renderAcademicPeriodList();
  if (selectedAcademicPeriodId) {
    await loadSelectedAcademicPeriodSummary();
  } else if (detail) {
    detail.innerHTML = '<div class="empty">Create an academic period to begin tracking period Aggregate Points and leadership.</div>';
  }
}

function renderAcademicPeriodList() {
  const el = document.getElementById('academicPeriodList');
  if (!el) return;
  if (!academicPeriodRows.length) {
    el.innerHTML = '<div class="empty">No academic periods yet. Use Create Academic Period to add the first one.</div>';
    return;
  }
  el.innerHTML = academicPeriodRows.map(p => {
    const active = p.is_active === true;
    const selected = p.id === selectedAcademicPeriodId;
    return '<button type="button" class="btn" style="display:block;width:100%;text-align:left;margin:0 0 9px;padding:12px;border:1px solid ' +
      (selected ? '#153b7a' : '#d9e2ef') + ';background:' + (selected ? '#eef4ff' : '#fff') +
      '" onclick="selectAcademicPeriod(\'' + esc(p.id) + '\')">' +
      '<div style="display:flex;justify-content:space-between;gap:8px;align-items:center"><strong>' + esc(p.name) +
      '</strong><span class="tag ' + (active ? 'plus' : '') + '">' + (active ? 'ACTIVE' : 'CLOSED') + '</span></div>' +
      '<div class="small" style="margin-top:6px">' + esc(p.start_date) + ' — ' + esc(p.end_date) + '</div>' +
      '<div class="small">' + (Number(p.active_student_count) || 0) + ' active student(s)</div></button>';
  }).join('');
}

async function selectAcademicPeriod(periodId) {
  selectedAcademicPeriodId = periodId;
  selectedPeriodLeadershipSummary = null;
  renderAcademicPeriodList();
  await loadSelectedAcademicPeriodSummary();
}

async function loadSelectedAcademicPeriodSummary() {
  const el = document.getElementById('academicPeriodDetail');
  if (!el || !selectedAcademicPeriodId || !authSession) return;
  el.innerHTML = '<div class="notice">Loading period scores and leadership...</div>';
  const periodId = selectedAcademicPeriodId;
  const result = await supabaseClient.rpc('teacher_get_period_leadership_summary', { p_period_id: periodId });
  if (periodId !== selectedAcademicPeriodId) return;
  if (result.error) {
    selectedPeriodLeadershipSummary = null;
    el.innerHTML = '<div class="notice" style="background:#fff0f0;border-color:#e6bcbc">Period details could not be loaded: ' + esc(result.error.message) + '</div>';
    return;
  }
  selectedPeriodLeadershipSummary = result.data || null;
  renderAcademicPeriodDetail();
}

function renderAcademicPeriodDetail() {
  const el = document.getElementById('academicPeriodDetail');
  const summary = selectedPeriodLeadershipSummary;
  if (!el) return;
  if (!summary || !summary.period) {
    el.innerHTML = '<div class="empty">Select an academic period to view its scores and leadership.</div>';
    return;
  }
  const period = summary.period;
  const active = period.is_active === true;
  const students = summary.students || [];
  const roles = summary.roles || [];
  const appointments = summary.appointments || [];
  const auditEvents = summary.audit_events || [];
  const activeAppointments = appointments.filter(a => !a.ended_at);

  const scoreRows = students.length ? students.map(s => {
    const name = [s.first_name, s.last_name].filter(Boolean).join(' ').trim() || 'Unnamed student';
    const membership = s.is_current_class_member ? '' : ' <span class="small">(historical class member)</span>';
    return '<tr><td>' + (Number(s.period_rank) || '—') + '</td><td>' + esc(name) + membership +
      '</td><td class="points">' + (Number(s.aggregate_points) || 0) + '</td><td>' +
      esc(s.current_role_title || '—') + '</td></tr>';
  }).join('') : '<tr><td colspan="4" class="empty">No students are recorded in this period.</td></tr>';

  const roleCards = roles.map(role => {
    const holder = role.current_holder;
    const holderName = holder ? [holder.first_name, holder.last_name].filter(Boolean).join(' ').trim() : '';
    const candidates = students.filter(s => s.is_active && s.is_current_class_member && !s.current_role_key);
    const canAppoint = active && candidates.length > 0;
    let actions = '<button type="button" class="btn primary" ' + (canAppoint ? '' : 'disabled') +
      ' onclick="openLeadershipAppointmentModal(\'' + esc(role.role_key) + '\')">' +
      (holder ? 'Replace holder' : 'Appoint student') + '</button>';
    if (holder) actions += '<button type="button" class="btn" onclick="openEndLeadershipAppointmentModal(\'' +
      esc(holder.appointment_id) + '\')">End appointment</button>';
    actions += '<button type="button" class="btn" onclick="openLeadershipRoleTitleModal(\'' +
      esc(role.role_key) + '\',\'' + encodeURIComponent(role.title) + '\')">Edit title</button>';
    return '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef;margin:0">' +
      '<div class="summary-title"><div><h3 style="margin:0">' + esc(role.title) + '</h3><div class="small">Role key: ' +
      esc(role.role_key) + '</div></div><span class="tag ' + (holder ? 'plus' : '') + '">' +
      (holder ? 'APPOINTED' : 'VACANT') + '</span></div><div style="margin:10px 0">' +
      (holder ? '<strong>' + esc(holderName || 'Student') + '</strong><div class="small">Period Aggregate: ' +
        (Number(holder.aggregate_points) || 0) + '</div>' : '<span class="small">No current holder.</span>') +
      '</div><div class="controls" style="margin:0">' + actions + '</div>' +
      (active && !candidates.length && !holder ? '<div class="small" style="margin-top:8px">No eligible unappointed students are available.</div>' : '') +
      (!active ? '<div class="small" style="margin-top:8px">Appointments are locked because this period is closed.</div>' : '') +
      '</div>';
  }).join('');

  const appointmentRows = appointments.length ? appointments.map(a => {
    const name = [a.first_name, a.last_name].filter(Boolean).join(' ').trim() || 'Student';
    return '<tr><td>' + esc(name) + '</td><td>' + esc(a.role_title) + '</td><td>' +
      esc(a.appointed_at || '') + '</td><td>' +
      (a.ended_at ? esc(a.ended_at) : '<span class="tag plus">CURRENT</span>') +
      '</td><td>' + esc(a.end_reason || a.appointment_reason || '') + '</td></tr>';
  }).join('') : '<tr><td colspan="5" class="empty">No appointments recorded yet.</td></tr>';

  const auditRows = auditEvents.length ? auditEvents.map(a =>
    '<div style="padding:10px 0;border-bottom:1px solid #edf0f5"><strong>' +
    esc(a.event_type || 'Event') + '</strong><div class="small">' + esc(a.reason || '') +
    '</div><div class="small">' + esc(a.created_at || '') + '</div></div>'
  ).join('') : '<div class="empty">No audit events recorded.</div>';

  el.innerHTML =
    '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef">' +
      '<div class="summary-title"><div><h2 style="margin:0">' + esc(period.name) + '</h2>' +
      '<div class="small">' + esc(period.start_date) + ' — ' + esc(period.end_date) + '</div>' +
      '<div class="small">' + students.length + ' student record(s) • ' + activeAppointments.length + ' active leadership appointment(s)</div></div>' +
      '<div class="controls" style="margin:0"><span class="tag ' + (active ? 'plus' : '') + '">' +
      (active ? 'ACTIVE PERIOD' : 'CLOSED PERIOD') + '</span><button type="button" class="btn" onclick="openAcademicPeriodModal(\'' +
      esc(period.id) + '\')">Edit period</button><button type="button" class="btn" onclick="loadSelectedAcademicPeriodSummary()">Refresh</button></div></div>' +
      '<div class="notice" style="margin-top:12px">Period Aggregate Points are independent of global Aggregate Points and Spendable Points. Class Champion ranking remains separate from leadership appointments.</div></div>' +
    '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef"><h3>Period Aggregate Points ranking</h3><div style="overflow-x:auto">' +
      '<table><thead><tr><th>Rank</th><th>Student</th><th>Period Aggregate</th><th>Current leadership role</th></tr></thead><tbody>' +
      scoreRows + '</tbody></table></div></div>' +
    '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef"><h3>Leadership appointments</h3><div class="grid2">' +
      roleCards + '</div></div>' +
    '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef"><h3>Appointment history</h3><div style="overflow-x:auto">' +
      '<table><thead><tr><th>Student</th><th>Role title snapshot</th><th>Appointed</th><th>Ended</th><th>Reason</th></tr></thead><tbody>' +
      appointmentRows + '</tbody></table></div></div>' +
    '<div class="card" style="box-shadow:none;border:1px solid #d9e2ef"><h3>Audit history</h3>' + auditRows + '</div>';
}

function openAcademicPeriodModal(periodId) {
  if (!authSession) return showTab('account');
  const classId = selectedAcademicPeriodClassId || syncAcademicPeriodClassSelect();
  if (!classId) return alert('Select an active class first.');
  const period = periodId ? academicPeriodRows.find(p => p.id === periodId) : null;
  const title = period ? 'Edit Academic Period' : 'Create Academic Period';
  const today = new Date().toISOString().slice(0, 10);
  const body =
    '<div class="formrow"><label>Period name</label><input id="academicPeriodName" maxlength="100" value="' + esc(period?.name || '') + '" placeholder="e.g. Term 1" autofocus></div>' +
    '<div class="formrow"><label>Start date</label><input id="academicPeriodStart" type="date" value="' + esc(period?.start_date || today) + '"></div>' +
    '<div class="formrow"><label>End date</label><input id="academicPeriodEnd" type="date" value="' + esc(period?.end_date || '') + '"></div>' +
    '<div class="formrow"><label><input id="academicPeriodActive" type="checkbox" ' +
      (period ? (period.is_active ? 'checked' : '') : 'checked') + '> Active period</label></div>' +
    '<div class="formrow"><label>Reason for creating or updating this period</label><textarea id="academicPeriodReason" rows="3" maxlength="1000" placeholder="Enter a reason for the audit history."></textarea></div>';
  openModal(title, body, async () => {
    const name = document.getElementById('academicPeriodName')?.value.trim() || '';
    const startDate = document.getElementById('academicPeriodStart')?.value || '';
    const endDate = document.getElementById('academicPeriodEnd')?.value || '';
    const isActive = !!document.getElementById('academicPeriodActive')?.checked;
    const reason = document.getElementById('academicPeriodReason')?.value.trim() || '';
    if (!name || !startDate || !endDate || !reason) return alert('Enter the period name, both dates, and a reason.');
    if (endDate < startDate) return alert('The end date must be on or after the start date.');
    const result = await supabaseClient.rpc('teacher_save_class_academic_period', {
      p_class_id: classId,
      p_period_id: period?.id || null,
      p_name: name,
      p_start_date: startDate,
      p_end_date: endDate,
      p_is_active: isActive,
      p_reason: reason
    });
    if (result.error) return alert('Could not save academic period: ' + result.error.message);
    closeModal();
    selectedAcademicPeriodId = result.data || period?.id || '';
    await loadAcademicPeriods();
  }, period ? 'Save changes' : 'Create period');
}

function openLeadershipRoleTitleModal(roleKey, encodedTitle) {
  const currentTitle = decodeURIComponent(encodedTitle || '');
  const body =
    '<div class="formrow"><label>Role title</label><input id="leadershipRoleTitle" maxlength="60" value="' + esc(currentTitle) + '" autofocus></div>' +
    '<div class="formrow"><label>Reason for title change</label><textarea id="leadershipRoleTitleReason" rows="3" maxlength="1000" placeholder="Enter a reason for the audit history."></textarea></div>';
  openModal('Edit Leadership Role Title', body, async () => {
    const title = document.getElementById('leadershipRoleTitle')?.value.trim() || '';
    const reason = document.getElementById('leadershipRoleTitleReason')?.value.trim() || '';
    if (!title || !reason) return alert('Enter a title and a reason.');
    const result = await supabaseClient.rpc('teacher_set_period_leadership_role_title', {
      p_period_id: selectedAcademicPeriodId,
      p_role_key: roleKey,
      p_title: title,
      p_reason: reason
    });
    if (result.error) return alert('Could not update role title: ' + result.error.message);
    closeModal();
    await loadSelectedAcademicPeriodSummary();
  }, 'Save title');
}

function openLeadershipAppointmentModal(roleKey) {
  const summary = selectedPeriodLeadershipSummary;
  const period = summary?.period;
  if (!period || !period.is_active) return alert('Leadership appointments are only available in an active period.');
  const candidates = (summary.students || [])
    .filter(s => s.is_active && s.is_current_class_member && !s.current_role_key)
    .sort((a, b) => {
      const rankA = Number(a.period_rank) || Number.MAX_SAFE_INTEGER;
      const rankB = Number(b.period_rank) || Number.MAX_SAFE_INTEGER;
      return rankA - rankB;
    });
  if (!candidates.length) return alert('There are no eligible unappointed students in this class.');
  const role = (summary.roles || []).find(r => r.role_key === roleKey);
  if (!role) return alert('The selected leadership role is unavailable.');
  const options = candidates.map(s => {
    const name = [s.first_name, s.last_name].filter(Boolean).join(' ').trim() || 'Unnamed student';
    const rank = Number(s.period_rank) || '—';
    const points = Number(s.aggregate_points) || 0;
    const label = '#' + rank + ' — ' + name + ' — ' + points + ' Period Aggregate Points';
    return '<option value="' + esc(s.student_id) + '">' + esc(label) + '</option>';
  }).join('');
  const body =
    '<div class="notice">Candidates are ordered by Period Aggregate Points (highest first). Equal totals follow the earliest qualifying award timestamp. Spendable Points are not used for leadership ranking. ' +
    (role.current_holder ? 'The current holder will be ended and preserved in history when the successor is appointed.' : 'Select an eligible student for this leadership position.') + '</div>' +
    '<div class="formrow"><label>Student (rank and Period Aggregate Points)</label><select id="leadershipCandidate" class="select">' + options + '</select></div>' +
    '<div class="formrow"><label>Appointment / replacement reason</label><textarea id="leadershipAppointmentReason" rows="3" maxlength="1000" placeholder="Enter the reason for this appointment."></textarea></div>';
  openModal(role.current_holder ? 'Replace ' + role.title : 'Appoint ' + role.title, body, async () => {
    const studentId = document.getElementById('leadershipCandidate')?.value || '';
    const reason = document.getElementById('leadershipAppointmentReason')?.value.trim() || '';
    if (!studentId || !reason) return alert('Select a student and enter a reason.');
    const result = await supabaseClient.rpc('teacher_appoint_period_leader', {
      p_period_id: selectedAcademicPeriodId,
      p_student_id: studentId,
      p_role_key: roleKey,
      p_reason: reason
    });
    if (result.error) return alert('Could not appoint student: ' + result.error.message);
    closeModal();
    await loadSelectedAcademicPeriodSummary();
    alert('Leadership appointment saved. Appointment ID: ' + result.data);
  }, 'Confirm appointment');
}

function openEndLeadershipAppointmentModal(appointmentId) {
  const body =
    '<div class="notice">This ends the current appointment but preserves its history. It does not delete the appointment record.</div>' +
    '<div class="formrow"><label>Reason for ending the appointment</label><textarea id="leadershipEndReason" rows="3" maxlength="1000" placeholder="Enter the reason."></textarea></div>';
  openModal('End Leadership Appointment', body, async () => {
    const reason = document.getElementById('leadershipEndReason')?.value.trim() || '';
    if (!reason) return alert('Enter a reason for ending the appointment.');
    const result = await supabaseClient.rpc('teacher_end_period_leadership_appointment', {
      p_appointment_id: appointmentId,
      p_reason: reason
    });
    if (result.error) return alert('Could not end appointment: ' + result.error.message);
    closeModal();
    await loadSelectedAcademicPeriodSummary();
  }, 'End appointment');
}
