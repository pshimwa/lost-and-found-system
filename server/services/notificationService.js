const db = require('../config/database');
const { makeVoiceCall, sendSms } = require('./twilioService');
const { sendEmail } = require('./mailerService');
const { maskDocument } = require('../utils/maskDocument');
const {
  buildRegistrySnapshot,
  buildLostReportSnapshot,
  serializeSnapshot
} = require('../utils/personSnapshots');

function buildVoiceScript(caseRow, person) {
  return `Hello ${person.full_name}. Your ${caseRow.item_type} with number ending in ${maskDocument(caseRow.document_number || '').slice(-4)} has been found at ${caseRow.district}, ${caseRow.sector}. Please visit ${caseRow.pickup_point_name} to collect it. Thank you.`;
}

function buildSmsMessage(caseRow) {
  return `Lost&Found: ${caseRow.item_type} ref ${caseRow.reference_code} found at ${caseRow.district}/${caseRow.sector}. Pickup: ${caseRow.pickup_point_name}.`;
}

function buildEmailTemplate(caseRow, person) {
  return {
    subject: `Your ${caseRow.item_type} was found - ${caseRow.reference_code}`,
    text: `Hello ${person.full_name}, your ${caseRow.item_type} with reference ${caseRow.reference_code} has been found. Pickup point: ${caseRow.pickup_point_name}, ${caseRow.district} ${caseRow.sector}.`,
    html: `<p>Hello <strong>${person.full_name}</strong>,</p><p>Your <strong>${caseRow.item_type}</strong> has been found.</p><p>Reference: <strong>${caseRow.reference_code}</strong><br/>Pickup point: <strong>${caseRow.pickup_point_name}</strong><br/>Location: ${caseRow.district}, ${caseRow.sector}</p>`
  };
}

function buildLostMatchVoiceScript(foundCase, lostCase) {
  return `Hello ${lostCase.reporter_name}. An item matching your lost report ${lostCase.reference_code} has been found. Reference ${foundCase.reference_code}. Please visit ${foundCase.pickup_point_name} in ${foundCase.district}, ${foundCase.sector}.`;
}

function buildLostMatchSms(foundCase, lostCase) {
  return `Lost&Found: A match was found for your lost report ${lostCase.reference_code}. Found item ref ${foundCase.reference_code}. Pickup: ${foundCase.pickup_point_name}, ${foundCase.district}/${foundCase.sector}.`;
}

function buildLostMatchEmail(foundCase, lostCase) {
  return {
    subject: `Possible match found for your lost item - ${lostCase.reference_code}`,
    text: `Hello ${lostCase.reporter_name}, an item matching your lost report ${lostCase.reference_code} has been found. Found item reference: ${foundCase.reference_code}. Pickup point: ${foundCase.pickup_point_name}, ${foundCase.district} ${foundCase.sector}.`,
    html: `<p>Hello <strong>${lostCase.reporter_name}</strong>,</p><p>An item matching your lost report <strong>${lostCase.reference_code}</strong> has been found.</p><p>Found item reference: <strong>${foundCase.reference_code}</strong><br/>Pickup point: <strong>${foundCase.pickup_point_name}</strong><br/>Location: ${foundCase.district}, ${foundCase.sector}</p>`
  };
}

async function logNotification({
  caseId,
  channel,
  recipient,
  message,
  sid,
  status,
  recipientDetails
}) {
  await db('notifications').insert({
    case_id: caseId,
    channel,
    recipient,
    recipient_details: serializeSnapshot(recipientDetails),
    message,
    twilio_sid: sid || null,
    status,
    sent_at: new Date().toISOString(),
    updated_at: new Date().toISOString()
  });
}

async function notifyCase(caseRow, person) {
  const results = [];
  const hasPhone = Boolean(person.phone);
  const hasEmail = Boolean(person.email);
  const recipientDetails = buildRegistrySnapshot(person);

  if (!hasPhone && !hasEmail) {
    throw new Error('Matched person has no phone or email for notification');
  }

  if (hasPhone) {
    const voiceText = buildVoiceScript(caseRow, person);
    const voiceTwiml = `<Response><Say>${voiceText}</Say></Response>`;

    try {
      const voiceResult = await makeVoiceCall({ to: person.phone, twiml: voiceTwiml });
      const voiceStatus = voiceResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: caseRow.id,
        channel: 'VOICE',
        recipient: person.phone,
        recipientDetails,
        message: voiceText,
        sid: voiceResult.sid,
        status: voiceStatus
      });
      results.push({ channel: 'VOICE', ...voiceResult, status: voiceStatus });
    } catch (error) {
      await logNotification({
        caseId: caseRow.id,
        channel: 'VOICE',
        recipient: person.phone,
        recipientDetails,
        message: voiceText,
        status: 'FAILED'
      });
      results.push({ channel: 'VOICE', sent: false, status: 'FAILED', error: error.message });
    }

    const smsBody = buildSmsMessage(caseRow);
    try {
      const smsResult = await sendSms({ to: person.phone, body: smsBody });
      const smsStatus = smsResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: caseRow.id,
        channel: 'SMS',
        recipient: person.phone,
        recipientDetails,
        message: smsBody,
        sid: smsResult.sid,
        status: smsStatus
      });
      results.push({ channel: 'SMS', ...smsResult, status: smsStatus });
    } catch (error) {
      await logNotification({
        caseId: caseRow.id,
        channel: 'SMS',
        recipient: person.phone,
        recipientDetails,
        message: smsBody,
        status: 'FAILED'
      });
      results.push({ channel: 'SMS', sent: false, status: 'FAILED', error: error.message });
    }
  }

  if (hasEmail) {
    const emailPayload = buildEmailTemplate(caseRow, person);
    try {
      const emailResult = await sendEmail({
        to: person.email,
        subject: emailPayload.subject,
        text: emailPayload.text,
        html: emailPayload.html
      });
      const emailStatus = emailResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: caseRow.id,
        channel: 'EMAIL',
        recipient: person.email,
        recipientDetails,
        message: emailPayload.text,
        sid: emailResult.messageId,
        status: emailStatus
      });
      results.push({ channel: 'EMAIL', ...emailResult, status: emailStatus });
    } catch (error) {
      await logNotification({
        caseId: caseRow.id,
        channel: 'EMAIL',
        recipient: person.email,
        recipientDetails,
        message: emailPayload.text,
        status: 'FAILED'
      });
      results.push({ channel: 'EMAIL', sent: false, status: 'FAILED', error: error.message });
    }
  }

  await db('found_cases')
    .where({ id: caseRow.id })
    .update({
      status: 'NOTIFIED',
      last_notified_details: serializeSnapshot(recipientDetails),
      updated_at: new Date().toISOString()
    });

  return results;
}

async function notifyLostCaseMatch(foundCase, lostCase) {
  const results = [];
  const hasPhone = Boolean(lostCase.reporter_phone);
  const hasEmail = Boolean(lostCase.reporter_email);
  const recipientDetails = buildLostReportSnapshot(lostCase);

  if (!hasPhone && !hasEmail) {
    throw new Error('Lost report has no phone or email for notification');
  }

  if (hasPhone) {
    const voiceText = buildLostMatchVoiceScript(foundCase, lostCase);
    const voiceTwiml = `<Response><Say>${voiceText}</Say></Response>`;

    try {
      const voiceResult = await makeVoiceCall({ to: lostCase.reporter_phone, twiml: voiceTwiml });
      const voiceStatus = voiceResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: foundCase.id,
        channel: 'VOICE',
        recipient: lostCase.reporter_phone,
        recipientDetails,
        message: voiceText,
        sid: voiceResult.sid,
        status: voiceStatus
      });
      results.push({ channel: 'VOICE', ...voiceResult, status: voiceStatus });
    } catch (error) {
      await logNotification({
        caseId: foundCase.id,
        channel: 'VOICE',
        recipient: lostCase.reporter_phone,
        recipientDetails,
        message: voiceText,
        status: 'FAILED'
      });
      results.push({ channel: 'VOICE', sent: false, status: 'FAILED', error: error.message });
    }

    const smsBody = buildLostMatchSms(foundCase, lostCase);
    try {
      const smsResult = await sendSms({ to: lostCase.reporter_phone, body: smsBody });
      const smsStatus = smsResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: foundCase.id,
        channel: 'SMS',
        recipient: lostCase.reporter_phone,
        recipientDetails,
        message: smsBody,
        sid: smsResult.sid,
        status: smsStatus
      });
      results.push({ channel: 'SMS', ...smsResult, status: smsStatus });
    } catch (error) {
      await logNotification({
        caseId: foundCase.id,
        channel: 'SMS',
        recipient: lostCase.reporter_phone,
        recipientDetails,
        message: smsBody,
        status: 'FAILED'
      });
      results.push({ channel: 'SMS', sent: false, status: 'FAILED', error: error.message });
    }
  }

  if (hasEmail) {
    const emailPayload = buildLostMatchEmail(foundCase, lostCase);
    try {
      const emailResult = await sendEmail({
        to: lostCase.reporter_email,
        subject: emailPayload.subject,
        text: emailPayload.text,
        html: emailPayload.html
      });
      const emailStatus = emailResult.sent ? 'SENT' : 'FAILED';
      await logNotification({
        caseId: foundCase.id,
        channel: 'EMAIL',
        recipient: lostCase.reporter_email,
        recipientDetails,
        message: emailPayload.text,
        sid: emailResult.messageId,
        status: emailStatus
      });
      results.push({ channel: 'EMAIL', ...emailResult, status: emailStatus });
    } catch (error) {
      await logNotification({
        caseId: foundCase.id,
        channel: 'EMAIL',
        recipient: lostCase.reporter_email,
        recipientDetails,
        message: emailPayload.text,
        status: 'FAILED'
      });
      results.push({ channel: 'EMAIL', sent: false, status: 'FAILED', error: error.message });
    }
  }

  await db.transaction(async (trx) => {
    await trx('found_cases')
      .where({ id: foundCase.id })
      .update({
        status: 'NOTIFIED',
        last_notified_details: serializeSnapshot(recipientDetails),
        updated_at: new Date().toISOString()
      });

    await trx('lost_cases')
      .where({ id: lostCase.id })
      .update({
        status: 'NOTIFIED',
        notified_at: new Date().toISOString(),
        updated_at: new Date().toISOString()
      });
  });

  return results;
}

module.exports = {
  notifyCase,
  notifyLostCaseMatch
};
