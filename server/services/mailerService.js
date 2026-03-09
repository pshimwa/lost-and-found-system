const { createTransporter } = require('../config/mailer');

const transporter = createTransporter();

async function sendEmail({ to, subject, html, text }) {
  if (!to) {
    return { sent: false, reason: 'no-recipient' };
  }

  if (!transporter) {
    return {
      sent: true,
      mock: true,
      messageId: `mock-email-${Date.now()}`
    };
  }

  const info = await transporter.sendMail({
    from: process.env.EMAIL_FROM,
    to,
    subject,
    html,
    text
  });

  return {
    sent: true,
    mock: false,
    messageId: info.messageId
  };
}

module.exports = {
  sendEmail
};
