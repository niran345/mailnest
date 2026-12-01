/// Email provider presets. Users sign in with an "app password",
/// which works with IMAP/SMTP on all of these providers.
class MailProvider {
  final String id;
  final String label;
  final String imapHost;
  final int imapPort;
  final String smtpHost;
  final int smtpPort;
  final String help;

  const MailProvider({
    required this.id,
    required this.label,
    required this.imapHost,
    required this.imapPort,
    required this.smtpHost,
    required this.smtpPort,
    required this.help,
  });
}

const List<MailProvider> kProviders = [
  MailProvider(
    id: 'gmail',
    label: 'Gmail',
    imapHost: 'imap.gmail.com',
    imapPort: 993,
    smtpHost: 'smtp.gmail.com',
    smtpPort: 465,
    help: 'Turn on 2-Step Verification, then create an App Password at '
        'myaccount.google.com/apppasswords and paste it below.',
  ),
  MailProvider(
    id: 'yahoo',
    label: 'Yahoo Mail',
    imapHost: 'imap.mail.yahoo.com',
    imapPort: 993,
    smtpHost: 'smtp.mail.yahoo.com',
    smtpPort: 465,
    help: 'In Yahoo Account Security, choose "Generate app password" and paste it below.',
  ),
  MailProvider(
    id: 'icloud',
    label: 'iCloud Mail',
    imapHost: 'imap.mail.me.com',
    imapPort: 993,
    smtpHost: 'smtp.mail.me.com',
    smtpPort: 587,
    help: 'At account.apple.com, create an app-specific password and paste it below.',
  ),
  MailProvider(
    id: 'zoho',
    label: 'Zoho Mail',
    imapHost: 'imap.zoho.com',
    imapPort: 993,
    smtpHost: 'smtp.zoho.com',
    smtpPort: 465,
    help: 'Enable IMAP in Zoho Mail settings and use an application-specific password.',
  ),
  MailProvider(
    id: 'custom',
    label: 'Other (IMAP / SMTP)',
    imapHost: '',
    imapPort: 993,
    smtpHost: '',
    smtpPort: 465,
    help: 'Enter the IMAP and SMTP server details from your email provider or web host.',
  ),
];

class MailAccount {
  final String name;
  final String email;
  final String password;
  final String imapHost;
  final int imapPort;
  final String smtpHost;
  final int smtpPort;

  const MailAccount({
    required this.name,
    required this.email,
    required this.password,
    required this.imapHost,
    required this.imapPort,
    required this.smtpHost,
    required this.smtpPort,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'email': email,
        'password': password,
        'imapHost': imapHost,
        'imapPort': imapPort,
        'smtpHost': smtpHost,
        'smtpPort': smtpPort,
      };

  factory MailAccount.fromJson(Map<String, dynamic> j) => MailAccount(
        name: j['name'] as String? ?? '',
        email: j['email'] as String,
        password: j['password'] as String,
        imapHost: j['imapHost'] as String,
        imapPort: j['imapPort'] as int,
        smtpHost: j['smtpHost'] as String,
        smtpPort: j['smtpPort'] as int,
      );
}
