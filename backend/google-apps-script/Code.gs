const SCRIPT_SECRET_PROPERTY = 'API_SECRET';
const DEFAULT_SENDER_NAME = 'Productivity Manager';
const MAX_SUBJECT_LENGTH = 200;
const MAX_HTML_LENGTH = 190000;

function jsonResponse(payload) {
  return ContentService.createTextOutput(JSON.stringify(payload))
    .setMimeType(ContentService.MimeType.JSON);
}

function doGet() {
  return jsonResponse({
    ok: true,
    service: 'productivity-manager-email-relay',
    remainingQuota: MailApp.getRemainingDailyQuota(),
  });
}

function doPost(event) {
  try {
    const request = JSON.parse(
      event && event.postData && event.postData.contents
        ? event.postData.contents
        : '{}',
    );
    const expectedSecret = PropertiesService.getScriptProperties()
      .getProperty(SCRIPT_SECRET_PROPERTY);

    if (!expectedSecret || request.secret !== expectedSecret) {
      return jsonResponse({ ok: false, message: 'Unauthorized request.' });
    }

    const to = String(request.to || '').trim().toLowerCase();
    const subject = String(request.subject || '').trim();
    const text = String(request.text || 'Email xác thực từ Productivity Manager.');
    const html = String(request.html || '');
    const fromName = String(request.fromName || DEFAULT_SENDER_NAME).trim();

    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(to)) {
      return jsonResponse({ ok: false, message: 'Invalid recipient email.' });
    }
    if (!subject || subject.length > MAX_SUBJECT_LENGTH) {
      return jsonResponse({ ok: false, message: 'Invalid email subject.' });
    }
    if (!html || html.length > MAX_HTML_LENGTH) {
      return jsonResponse({ ok: false, message: 'Invalid email content.' });
    }

    const remainingQuota = MailApp.getRemainingDailyQuota();
    if (remainingQuota < 1) {
      return jsonResponse({
        ok: false,
        message: 'The Google email sending quota has been reached.',
      });
    }

    MailApp.sendEmail({
      to: to,
      subject: subject,
      body: text,
      htmlBody: html,
      name: fromName || DEFAULT_SENDER_NAME,
    });

    return jsonResponse({
      ok: true,
      remainingQuota: Math.max(remainingQuota - 1, 0),
    });
  } catch (error) {
    console.error(error);
    return jsonResponse({
      ok: false,
      message: 'The email could not be sent.',
    });
  }
}

function authorizeMailAccess() {
  return MailApp.getRemainingDailyQuota();
}
