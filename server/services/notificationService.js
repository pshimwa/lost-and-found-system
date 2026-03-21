const db = require('../config/database');
const { sendSms } = require('./twilioService');
const { sendEmail } = require('./mailerService');
const { maskDocument } = require('../utils/maskDocument');
const {
  buildRegistrySnapshot,
  buildLostReportSnapshot,
  buildManualSnapshot,
  parseSnapshot,
  serializeSnapshot
} = require('../utils/personSnapshots');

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

function buildFinderMatchSms(caseRow, finder) {
  const recipientName = finder?.name || 'Reporter';
  return `Lost&Found: Hello ${recipientName}. The item you brought in, ref ${caseRow.reference_code}, now has a matched owner report. Staff will continue the release process.`;
}

function buildFinderMatchEmail(caseRow, finder) {
  const recipientName = finder?.name || 'Reporter';
  return {
    subject: `Matched item update - ${caseRow.reference_code}`,
    text: `Hello ${recipientName}, the item you brought in with reference ${caseRow.reference_code} now has a matched owner report. Staff will continue the release process.`,
    html: `<p>Hello <strong>${recipientName}</strong>,</p><p>The item you brought in with reference <strong>${caseRow.reference_code}</strong> now has a matched owner report.</p><p>Staff will continue the release process.</p>`
  };
}

function buildFinderResolvedSms(caseRow, finder) {
  const recipientName = finder?.name || 'Reporter';
  return `Lost&Found: Hello ${recipientName}. The item you brought in, ref ${caseRow.reference_code}, was resolved successfully and returned to the owner. Thank you.`;
}

function buildFinderResolvedEmail(caseRow, finder) {
  const recipientName = finder?.name || 'Reporter';
  return {
    subject: `Item resolved successfully - ${caseRow.reference_code}`,
    text: `Hello ${recipientName}, the item you brought in with reference ${caseRow.reference_code} was resolved successfully and returned to the owner. Thank you.`,
    html: `<p>Hello <strong>${recipientName}</strong>,</p><p>The item you brought in with reference <strong>${caseRow.reference_code}</strong> was resolved successfully and returned to the owner.</p><p>Thank you.</p>`
  };
}

function buildOwnerResolvedSms(caseRow, recipient) {
  const recipientName = recipient?.name || 'Owner';
  return `Lost&Found: Hello ${recipientName}. Your item ref ${caseRow.reference_code} was handed over successfully and this case is now resolved.`;
}

function buildOwnerResolvedEmail(caseRow, recipient) {
  const recipientName = recipient?.name || 'Owner';
  return {
    subject: `Item handover completed - ${caseRow.reference_code}`,
    text: `Hello ${recipientName}, your item with reference ${caseRow.reference_code} was handed over successfully and this case is now resolved.`,
    html: `<p>Hello <strong>${recipientName}</strong>,</p><p>Your item with reference <strong>${caseRow.reference_code}</strong> was handed over successfully and this case is now resolved.</p>`
  };
}

async function sendSmsNotification({
  caseId,
  to,
  body,
  recipientDetails,
  audience
}) {
  if (!to) {
    return {
      channel: 'SMS',
      audience,
      sent: false,
      status: 'FAILED',
      error: 'No phone number available'
    };
  }

  try {
    const smsResult = await sendSms({ to, body });
    const smsStatus = smsResult.sent ? 'SENT' : 'FAILED';
    await logNotification({
      caseId,
      channel: 'SMS',
      recipient: to,
      recipientDetails,
      message: body,
      sid: smsResult.sid,
      status: smsStatus
    });
    return { channel: 'SMS', audience, ...smsResult, status: smsStatus };
  } catch (error) {
    await logNotification({
      caseId,
      channel: 'SMS',
      recipient: to,
      recipientDetails,
      message: body,
      status: 'FAILED'
    });
    return {
      channel: 'SMS',
      audience,
      sent: false,
      status: 'FAILED',
      error: error.message
    };
  }
}

async function sendEmailNotification({
  caseId,
  to,
  emailPayload,
  recipientDetails,
  audience
}) {
  if (!to) {
    return {
      channel: 'EMAIL',
      audience,
      sent: false,
      status: 'FAILED',
      error: 'No email available'
    };
  }

  try {
    const emailResult = await sendEmail({
      to,
      subject: emailPayload.subject,
      text: emailPayload.text,
      html: emailPayload.html
    });
    const emailStatus = emailResult.sent ? 'SENT' : 'FAILED';
    await logNotification({
      caseId,
      channel: 'EMAIL',
      recipient: to,
      recipientDetails,
      message: emailPayload.text,
      sid: emailResult.messageId,
      status: emailStatus
    });
    return { channel: 'EMAIL', audience, ...emailResult, status: emailStatus };
  } catch (error) {
    await logNotification({
      caseId,
      channel: 'EMAIL',
      recipient: to,
      recipientDetails,
      message: emailPayload.text,
      status: 'FAILED'
    });
    return {
      channel: 'EMAIL',
      audience,
      sent: false,
      status: 'FAILED',
      error: error.message
    };
  }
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
  const finderDetails = parseSnapshot(caseRow.finder_details);
  const recipientDetails = buildRegistrySnapshot(person);

  if (!person?.phone && !person?.email) {
    return [{
      channel: 'CONTACT',
      sent: false,
      status: 'FAILED',
      error: 'Matched person has no contact details for notification'
    }];
  }

  let ownerDelivered = false;
  const ownerSmsResult = await sendSmsNotification({
    caseId: caseRow.id,
    to: person.phone,
    body: buildSmsMessage(caseRow),
    recipientDetails,
    audience: 'OWNER'
  });
  if (person.phone) {
    results.push(ownerSmsResult);
    ownerDelivered = ownerDelivered || ownerSmsResult.sent == true;
  }

  if (person.email) {
    const ownerEmailResult = await sendEmailNotification({
      caseId: caseRow.id,
      recipientDetails,
      to: person.email,
      emailPayload: buildEmailTemplate(caseRow, person),
      audience: 'OWNER'
    });
    results.push(ownerEmailResult);
    ownerDelivered = ownerDelivered || ownerEmailResult.sent == true;
  }

  if (finderDetails?.phone || finderDetails?.email) {
    const finderRecipientDetails = buildManualSnapshot(finderDetails, {
      source: finderDetails.source || 'FINDER',
      source_label: finderDetails.source_label || 'Finder / Brought By'
    });
    if (finderDetails.phone) {
      results.push(await sendSmsNotification({
        caseId: caseRow.id,
        to: finderDetails.phone,
        body: buildFinderMatchSms(caseRow, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER'
      }));
    }
    if (finderDetails.email) {
      results.push(await sendEmailNotification({
        caseId: caseRow.id,
        to: finderDetails.email,
        emailPayload: buildFinderMatchEmail(caseRow, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER'
      }));
    }
  }

  if (ownerDelivered) {
    await db('found_cases')
      .where({ id: caseRow.id })
      .update({
        status: 'NOTIFIED',
        last_notified_details: serializeSnapshot(recipientDetails),
        updated_at: new Date().toISOString()
      });
  }

  return results;
}

async function notifyLostCaseMatch(foundCase, lostCase) {
  const results = [];
  const finderDetails = parseSnapshot(foundCase.finder_details);
  const recipientDetails = buildLostReportSnapshot(lostCase);

  if (!lostCase?.reporter_phone && !lostCase?.reporter_email) {
    return [{
      channel: 'CONTACT',
      sent: false,
      status: 'FAILED',
      error: 'Lost report has no contact details for notification'
    }];
  }

  let ownerDelivered = false;
  if (lostCase.reporter_phone) {
    const ownerSmsResult = await sendSmsNotification({
      caseId: foundCase.id,
      to: lostCase.reporter_phone,
      body: buildLostMatchSms(foundCase, lostCase),
      recipientDetails,
      audience: 'OWNER'
    });
    results.push(ownerSmsResult);
    ownerDelivered = ownerDelivered || ownerSmsResult.sent == true;
  }

  if (lostCase.reporter_email) {
    const ownerEmailResult = await sendEmailNotification({
      caseId: foundCase.id,
      to: lostCase.reporter_email,
      emailPayload: buildLostMatchEmail(foundCase, lostCase),
      recipientDetails,
      audience: 'OWNER'
    });
    results.push(ownerEmailResult);
    ownerDelivered = ownerDelivered || ownerEmailResult.sent == true;
  }

  if (finderDetails?.phone || finderDetails?.email) {
    const finderRecipientDetails = buildManualSnapshot(finderDetails, {
      source: finderDetails.source || 'FINDER',
      source_label: finderDetails.source_label || 'Finder / Brought By'
    });
    if (finderDetails.phone) {
      results.push(await sendSmsNotification({
        caseId: foundCase.id,
        to: finderDetails.phone,
        body: buildFinderMatchSms(foundCase, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER'
      }));
    }
    if (finderDetails.email) {
      results.push(await sendEmailNotification({
        caseId: foundCase.id,
        to: finderDetails.email,
        emailPayload: buildFinderMatchEmail(foundCase, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER'
      }));
    }
  }

  if (ownerDelivered) {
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
  }

  return results;
}

async function notifyCaseResolved(caseRow) {
  const resolutionDetails = parseSnapshot(caseRow.resolution_details);
  const finderDetails = parseSnapshot(caseRow.finder_details);
  if (!resolutionDetails && !finderDetails) {
    return [];
  }

  const results = [];

  if (resolutionDetails?.phone) {
    results.push(await sendSmsNotification({
      caseId: caseRow.id,
      to: resolutionDetails.phone,
      body: buildOwnerResolvedSms(caseRow, resolutionDetails),
      recipientDetails: resolutionDetails,
      audience: 'OWNER_RESOLVED'
    }));
  }

  if (resolutionDetails?.email) {
    results.push(await sendEmailNotification({
      caseId: caseRow.id,
      to: resolutionDetails.email,
      emailPayload: buildOwnerResolvedEmail(caseRow, resolutionDetails),
      recipientDetails: resolutionDetails,
      audience: 'OWNER_RESOLVED'
    }));
  }

  if (finderDetails?.phone || finderDetails?.email) {
    const finderRecipientDetails = buildManualSnapshot(finderDetails, {
      source: finderDetails.source || 'FINDER',
      source_label: finderDetails.source_label || 'Finder / Brought By'
    });
    if (finderDetails.phone) {
      results.push(await sendSmsNotification({
        caseId: caseRow.id,
        to: finderDetails.phone,
        body: buildFinderResolvedSms(caseRow, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER_RESOLVED'
      }));
    }
    if (finderDetails.email) {
      results.push(await sendEmailNotification({
        caseId: caseRow.id,
        to: finderDetails.email,
        emailPayload: buildFinderResolvedEmail(caseRow, finderDetails),
        recipientDetails: finderRecipientDetails,
        audience: 'FINDER_RESOLVED'
      }));
    }
  }

  return results;
}

module.exports = {
  notifyCase,
  notifyLostCaseMatch,
  notifyCaseResolved
};
