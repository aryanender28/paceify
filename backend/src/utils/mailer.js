import nodemailer from 'nodemailer';

let transport;

// SMTP when SMTP_HOST is set. MAIL_TRANSPORT=console prints mail to the server log instead,
// for local development only (it shows the reset code), and never in production.
function getTransport() {
  if (transport !== undefined) return transport;
  const { SMTP_HOST, SMTP_PORT, SMTP_SECURE, SMTP_USER, SMTP_PASS, MAIL_TRANSPORT, NODE_ENV } = process.env;
  if (SMTP_HOST) {
    const port = Number(SMTP_PORT) || 587;
    transport = nodemailer.createTransport({
      host: SMTP_HOST,
      port,
      secure: SMTP_SECURE ? SMTP_SECURE === 'true' : port === 465,
      auth: SMTP_USER ? { user: SMTP_USER, pass: SMTP_PASS } : undefined,
    });
  } else if (MAIL_TRANSPORT === 'console' && NODE_ENV !== 'production') {
    transport = 'console';
  } else {
    transport = null;
  }
  return transport;
}

// An object so tests can replace send().
export const mailer = {
  async send({ to, subject, text }) {
    const t = getTransport();
    if (t === 'console') {
      console.log(`[mail:console] To: ${to}\nSubject: ${subject}\n\n${text}\n`);
      return;
    }
    if (!t) throw new Error('Email is not configured: set SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS and MAIL_FROM');
    await t.sendMail({ from: process.env.MAIL_FROM || process.env.SMTP_USER, to, subject, text });
  },
};
