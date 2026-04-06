require('dotenv').config({ quiet: true });

const { createTransporter } = require('./config/mailer');

async function main() {
  const transporter = createTransporter();
  const required = {
    SMTP_HOST: process.env.SMTP_HOST,
    SMTP_PORT: process.env.SMTP_PORT,
    SMTP_USER: process.env.SMTP_USER,
    SMTP_PASS: process.env.SMTP_PASS,
    EMAIL_FROM: process.env.EMAIL_FROM,
  };

  const missing = Object.entries(required)
    .filter(([, value]) => !String(value || '').trim())
    .map(([key]) => key);

  if (missing.length > 0) {
    console.error(`SMTP test aborted. Missing env values: ${missing.join(', ')}`);
    process.exitCode = 1;
    return;
  }

  if (!transporter) {
    console.error('SMTP test aborted. Transporter could not be created.');
    process.exitCode = 1;
    return;
  }

  const to = 'imarand@proton.me';
  const subject = 'Hello from Rwanda Lost & Found SMTP test';
  const text = 'Hello. This is a direct SMTP test from server/app.js.';
  const html = '<p>Hello. This is a direct SMTP test from <strong>server/app.js</strong>.</p>';

  console.log('Verifying SMTP connection...');
  await transporter.verify();
  console.log('SMTP connection verified.');

  console.log(`Sending test email to ${to}...`);
  const info = await transporter.sendMail({
    from: process.env.EMAIL_FROM,
    to,
    subject,
    text,
    html,
  });

  console.log('SMTP send succeeded.');
  console.log(`Message ID: ${info.messageId}`);
  if (info.response) {
    console.log(`SMTP response: ${info.response}`);
  }
}

main().catch((error) => {
  console.error('SMTP test failed.');
  console.error(error && error.stack ? error.stack : error);
  process.exitCode = 1;
});
