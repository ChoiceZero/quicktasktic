import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home.dart' show AppLogo;
import 'l10n.dart';
import 'settings_page.dart' show SettingsCard;
import 'theme.dart';

const developer = 'Unax Martinez Llorente';
const repoUrl = 'https://github.com/ChoiceZero/quicktasktic';
const developerUrl = 'https://github.com/ChoiceZero';

const _privacyEs = '''Quicktasktic funciona 100% sin conexión.

• No recoge, envía ni vende ningún dato. No hay cuentas, anuncios, analíticas ni telemetría.
• La app no solicita permiso de acceso a Internet.
• Tus grupos, tareas y ajustes se guardan solo en un archivo dentro de este dispositivo.
• Los enlaces de tus tareas se abren en el navegador o app que elijas; a partir de ahí se aplica la política de esa web.
• Las copias de seguridad solo se crean cuando tú las exportas, y van al lugar que tú eliges.
• «Borrar todos los datos» elimina tus grupos y tareas. En Android, desinstalar la app también; en Windows y Linux el archivo se queda, así que bórralos antes.''';

const _privacyEn = '''Quicktasktic works 100% offline.

• It does not collect, send or sell any data. No accounts, ads, analytics or telemetry.
• The app does not ask for Internet access.
• Your groups, tasks and settings are stored only in a file on this device.
• Links in your tasks open in the browser or app you choose; from there, that site's policy applies.
• Backups are only created when you export them, and go where you choose.
• "Delete all data" removes your groups and tasks. On Android, uninstalling the app does too; on Windows and Linux the file stays, so delete them first.''';

String get privacyText => tr(_privacyEs, _privacyEn);

const licenseText =
    '''MIT License

Copyright (c) 2026 $developer

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.''';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.version});
  final String version;

  Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('No se pudo abrir el enlace', 'Could not open the link'))));
    }
  }

  void _text(BuildContext context, String title, String body) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
              children: [SelectableText(body, style: const TextStyle(fontSize: 15, height: 1.6))],
            ),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget card(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SettingsCard(children: children),
    );
    return Scaffold(
      appBar: AppBar(title: Text(tr('Acerca de', 'About'))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const SizedBox(height: 16),
              const Center(child: AppLogo(size: 56)),
              const SizedBox(height: 20),
              const Center(child: Text('Quicktasktic', style: TextStyle(fontSize: 28, letterSpacing: -0.4))),
              const SizedBox(height: 4),
              // The punchline.
              Center(
                child: Text(tr('La enésima app de tareas', 'Yet another todo app'), style: TextStyle(fontSize: 16, color: p.secondary)),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  tr('v$version · tareas y enlaces por grupos, solo en este dispositivo', 'v$version · tasks and links in groups, only on this device'),
                  style: TextStyle(fontFamily: mono, fontSize: 11, color: p.muted),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 32),
              card([
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(tr('Desarrollador', 'Developer')),
                  subtitle: const Text(developer),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _open(context, developerUrl),
                ),
                ListTile(
                  leading: const Icon(Icons.code),
                  title: Text(tr('Código fuente', 'Source code')),
                  subtitle: const Text(repoUrl),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _open(context, repoUrl),
                ),
              ]),
              card([
                ListTile(
                  leading: const Icon(Icons.favorite_outline),
                  title: Text(tr('Apóyame', 'Support me')),
                  subtitle: Text(tr('Dale una estrella al proyecto o compártelo', 'Star the project or share it')),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _open(context, repoUrl),
                ),
                ListTile(
                  leading: const Icon(Icons.bug_report_outlined),
                  title: Text(tr('Reportar un problema o sugerir una idea', 'Report a problem or suggest an idea')),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => _open(context, '$repoUrl/issues'),
                ),
              ]),
              card([
                ListTile(
                  leading: const Icon(Icons.privacy_tip_outlined),
                  title: Text(tr('Privacidad', 'Privacy')),
                  subtitle: Text(tr('Sin conexión y sin datos recogidos', 'Offline, no data collected')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _text(context, tr('Privacidad', 'Privacy'), privacyText),
                ),
                ListTile(
                  leading: const Icon(Icons.gavel_outlined),
                  title: Text(tr('Licencia y aviso legal', 'License and legal notice')),
                  subtitle: Text(tr('MIT · se ofrece «tal cual», sin garantías', 'MIT · provided "as is", without warranty')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => _text(context, tr('Licencia', 'License'), licenseText),
                ),
                ListTile(
                  leading: const Icon(Icons.article_outlined),
                  title: Text(tr('Licencias de terceros', 'Third-party licenses')),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showLicensePage(context: context, applicationName: 'Quicktasktic', applicationVersion: version),
                ),
              ]),
              Center(
                child: Text('© 2026 $developer', style: TextStyle(color: p.muted, fontSize: 12)),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}
