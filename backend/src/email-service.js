const nodemailer = require('nodemailer');

const defaultBrevoApiUrl = 'https://api.brevo.com/v3/smtp/email';

function positiveNumber(value, fallback) {
  const parsed = Number(value);
  return Number.isFinite(parsed) && parsed > 0 ? parsed : fallback;
}

function parseFromAddress(value) {
  const input = String(value || '').trim();
  const namedAddress = input.match(/^\s*"?([^"<]*)"?\s*<([^<>\s]+@[^<>\s]+)>\s*$/);
  if (namedAddress) {
    return {
      name: namedAddress[1].trim(),
      email: namedAddress[2].trim(),
    };
  }

  if (/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(input)) {
    return { name: '', email: input };
  }

  return { name: '', email: '' };
}

function resolveEmailTransport() {
  const configured = String(process.env.EMAIL_TRANSPORT || 'AUTO')
    .trim()
    .toUpperCase();

  if (configured === 'AUTO') {
    if (
      process.env.GOOGLE_APPS_SCRIPT_URL &&
      process.env.GOOGLE_APPS_SCRIPT_SECRET
    ) {
      return 'GOOGLE_APPS_SCRIPT';
    }
    return process.env.BREVO_API_KEY ? 'BREVO_API' : 'SMTP';
  }
  if (
    configured === 'GOOGLE' ||
    configured === 'GMAIL' ||
    configured === 'APPS_SCRIPT'
  ) {
    return 'GOOGLE_APPS_SCRIPT';
  }
  if (configured === 'BREVO' || configured === 'API' || configured === 'HTTPS') {
    return 'BREVO_API';
  }
  if (
    configured === 'GOOGLE_APPS_SCRIPT' ||
    configured === 'BREVO_API' ||
    configured === 'SMTP'
  ) {
    return configured;
  }

  throw new Error(
    `Unsupported EMAIL_TRANSPORT "${configured}". Use AUTO, GOOGLE_APPS_SCRIPT, BREVO_API or SMTP.`,
  );
}

function resolveSender() {
  const parsedFrom = parseFromAddress(process.env.EMAIL_FROM);
  const email = String(
    process.env.BREVO_SENDER_EMAIL ||
      process.env.EMAIL_FROM_ADDRESS ||
      parsedFrom.email ||
      process.env.SMTP_USER ||
      '',
  ).trim();
  const name = String(
    process.env.BREVO_SENDER_NAME ||
      process.env.EMAIL_FROM_NAME ||
      parsedFrom.name ||
      'Productivity Manager',
  ).trim();

  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
    throw new Error(
      'Email sender is not configured. Set BREVO_SENDER_EMAIL, EMAIL_FROM_ADDRESS, EMAIL_FROM or SMTP_USER.',
    );
  }

  return {
    name,
    email,
    formatted: name ? `${name} <${email}>` : email,
  };
}

async function sendWithBrevoApi({ to, subject, html }) {
  const apiKey = String(process.env.BREVO_API_KEY || '').trim();
  if (!apiKey) {
    throw new Error('BREVO_API_KEY is required when EMAIL_TRANSPORT=BREVO_API.');
  }
  if (typeof fetch !== 'function') {
    throw new Error('Brevo API transport requires Node.js 18 or newer.');
  }

  const sender = resolveSender();
  const timeoutMs = positiveNumber(process.env.BREVO_API_TIMEOUT_MS, 15000);
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const response = await fetch(
      process.env.BREVO_API_URL || defaultBrevoApiUrl,
      {
        method: 'POST',
        headers: {
          accept: 'application/json',
          'api-key': apiKey,
          'content-type': 'application/json',
        },
        body: JSON.stringify({
          sender: { name: sender.name, email: sender.email },
          to: [{ email: to }],
          subject,
          htmlContent: html,
        }),
        signal: controller.signal,
      },
    );

    const responseText = await response.text();
    let responseBody = null;
    try {
      responseBody = responseText ? JSON.parse(responseText) : null;
    } catch (_) {
      responseBody = null;
    }

    if (!response.ok) {
      const detail = responseBody?.message ||
        responseBody?.code ||
        response.statusText ||
        'Unknown Brevo API error';
      throw new Error(`Brevo API returned ${response.status}: ${detail}`);
    }

    return {
      transport: 'BREVO_API',
      messageId: responseBody?.messageId || null,
    };
  } catch (error) {
    if (error?.name === 'AbortError') {
      throw new Error(`Brevo API timed out after ${timeoutMs} ms.`);
    }
    throw error;
  } finally {
    clearTimeout(timeout);
  }
}

async function sendWithGoogleAppsScript({ to, subject, text, html }) {
  const urlValue = String(process.env.GOOGLE_APPS_SCRIPT_URL || '').trim();
  const secret = String(process.env.GOOGLE_APPS_SCRIPT_SECRET || '').trim();
  if (!urlValue) {
    throw new Error(
      'GOOGLE_APPS_SCRIPT_URL is required when EMAIL_TRANSPORT=GOOGLE_APPS_SCRIPT.',
    );
  }
  if (secret.length < 32) {
    throw new Error(
      'GOOGLE_APPS_SCRIPT_SECRET must contain at least 32 characters.',
    );
  }
  if (typeof fetch !== 'function') {
    throw new Error('Google Apps Script transport requires Node.js 18 or newer.');
  }

  let scriptUrl;
  try {
    scriptUrl = new URL(urlValue);
  } catch (_) {
    throw new Error('GOOGLE_APPS_SCRIPT_URL is not a valid URL.');
  }
  if (
    scriptUrl.protocol !== 'https:' ||
    scriptUrl.hostname !== 'script.google.com' ||
    !scriptUrl.pathname.endsWith('/exec')
  ) {
    throw new Error(
      'GOOGLE_APPS_SCRIPT_URL must be the HTTPS deployment URL from script.google.com ending in /exec.',
    );
  }

  const parsedFrom = parseFromAddress(process.env.EMAIL_FROM);
  const senderName = String(
    process.env.EMAIL_FROM_NAME ||
      parsedFrom.name ||
      'Productivity Manager',
  ).trim();
  const timeoutMs = positiveNumber(
    process.env.GOOGLE_APPS_SCRIPT_TIMEOUT_MS,
    20000,
  );
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const response = await fetch(scriptUrl, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({
        secret,
        to,
        subject,
        text,
        html,
        fromName: senderName,
      }),
      redirect: 'follow',
      signal: controller.signal,
    });

    const responseText = await response.text();
    let responseBody = null;
    try {
      responseBody = responseText ? JSON.parse(responseText) : null;
    } catch (_) {
      responseBody = null;
    }

    if (!response.ok || responseBody?.ok !== true) {
      const detail = responseBody?.message ||
        response.statusText ||
        'Google Apps Script did not return a successful JSON response. Check the deployment access and URL.';
      throw new Error(`Google Apps Script email failed: ${detail}`);
    }

    return {
      transport: 'GOOGLE_APPS_SCRIPT',
      messageId: null,
      remainingQuota: responseBody.remainingQuota ?? null,
    };
  } catch (error) {
    if (error?.name === 'AbortError') {
      throw new Error(`Google Apps Script timed out after ${timeoutMs} ms.`);
    }
    throw error;
  } finally {
    clearTimeout(timeout);
  }
}

async function sendWithSmtp({ to, subject, text, html }) {
  const host = String(process.env.SMTP_HOST || '').trim();
  const user = String(process.env.SMTP_USER || '').trim();
  const password = String(process.env.SMTP_PASSWORD || '');

  if (!host) {
    throw new Error('SMTP_HOST is required when EMAIL_TRANSPORT=SMTP.');
  }
  if (user && !password) {
    throw new Error('SMTP_PASSWORD is required when SMTP_USER is configured.');
  }

  const sender = resolveSender();
  const transporter = nodemailer.createTransport({
    host,
    port: positiveNumber(process.env.SMTP_PORT, 587),
    secure: process.env.SMTP_SECURE === 'true',
    auth: user ? { user, pass: password } : undefined,
    connectionTimeout: positiveNumber(
      process.env.SMTP_CONNECTION_TIMEOUT_MS,
      15000,
    ),
    greetingTimeout: positiveNumber(
      process.env.SMTP_GREETING_TIMEOUT_MS,
      10000,
    ),
    socketTimeout: positiveNumber(process.env.SMTP_SOCKET_TIMEOUT_MS, 30000),
    dnsTimeout: positiveNumber(process.env.SMTP_DNS_TIMEOUT_MS, 10000),
  });

  const info = await transporter.sendMail({
    from: process.env.EMAIL_FROM || sender.formatted,
    to,
    subject,
    text,
    html,
  });

  if (Array.isArray(info.accepted) && info.accepted.length === 0) {
    throw new Error('SMTP server did not accept the recipient address.');
  }

  return {
    transport: 'SMTP',
    messageId: info.messageId || null,
  };
}

async function sendTransactionalEmail(message) {
  const transport = resolveEmailTransport();
  if (transport === 'GOOGLE_APPS_SCRIPT') {
    return sendWithGoogleAppsScript(message);
  }
  if (transport === 'BREVO_API') {
    return sendWithBrevoApi(message);
  }
  return sendWithSmtp(message);
}

module.exports = {
  resolveEmailTransport,
  sendTransactionalEmail,
};
