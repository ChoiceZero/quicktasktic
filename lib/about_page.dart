import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home.dart' show AppLogo;
import 'theme.dart';

const developer = 'Unax Martinez Llorente';
const repoUrl = 'https://github.com/ChoiceZero/quicktasktic';
const developerUrl = 'https://github.com/ChoiceZero';

const privacyText = '''Quicktasktic funciona 100% sin conexión.

• No recoge, envía ni vende ningún dato. No hay cuentas, anuncios, analíticas ni telemetría.
• La app no solicita permiso de acceso a Internet.
• Tus grupos, tareas y ajustes se guardan solo en un archivo dentro de este dispositivo.
• Los enlaces de tus tareas se abren en el navegador o app que elijas; a partir de ahí se aplica la política de esa web.
• Las copias de seguridad solo se crean cuando tú las exportas, y van al lugar que tú eliges.
• Desinstalar la app o usar «Borrar todos los datos» elimina toda la información.''';

const licenseText = '''MIT License

Copyright (c) 2026 $developer

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.''';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.version});
  final String version;

  void _open(String url) => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);

  void _text(BuildContext context, String title, String body) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            appBar: AppBar(title: Text(title, style: const TextStyle(fontWeight: FontWeight.w800))),
            body: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(padding: const EdgeInsets.all(20), children: [SelectableText(body, style: const TextStyle(fontSize: 15, height: 1.5))]),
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
          child: Material(color: p.card, borderRadius: BorderRadius.circular(12), clipBehavior: Clip.antiAlias, child: Column(children: children)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Acerca de', style: TextStyle(fontWeight: FontWeight.w800))),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(padding: const EdgeInsets.all(16), children: [
            const SizedBox(height: 12),
            const Center(child: AppLogo(size: 88)),
            const SizedBox(height: 16),
            const Center(child: Text('Quicktasktic', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800))),
            Center(child: Text('Versión $version', style: TextStyle(color: p.muted))),
            const SizedBox(height: 8),
            Center(child: Text('Tareas por grupos, como tarjetas. 100% local.', style: TextStyle(color: p.muted), textAlign: TextAlign.center)),
            const SizedBox(height: 24),
            card([
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: const Text('Desarrollador'),
                subtitle: const Text(developer),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _open(developerUrl),
              ),
              ListTile(
                leading: const Icon(Icons.code),
                title: const Text('Código fuente'),
                subtitle: const Text(repoUrl),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _open(repoUrl),
              ),
            ]),
            card([
              ListTile(
                leading: const Icon(Icons.favorite, color: brand),
                title: const Text('Apóyame'),
                subtitle: const Text('Dale una estrella al proyecto o compártelo. ¡Ayuda mucho!'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _open(repoUrl),
              ),
              ListTile(
                leading: const Icon(Icons.bug_report_outlined),
                title: const Text('Reportar un problema o sugerir una idea'),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => _open('$repoUrl/issues'),
              ),
            ]),
            card([
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: const Text('Privacidad'),
                subtitle: const Text('Sin conexión, sin datos recogidos'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _text(context, 'Privacidad', privacyText),
              ),
              ListTile(
                leading: const Icon(Icons.gavel_outlined),
                title: const Text('Licencia y aviso legal'),
                subtitle: const Text('MIT · se ofrece «tal cual», sin garantías'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _text(context, 'Licencia', licenseText),
              ),
              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: const Text('Licencias de terceros'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showLicensePage(context: context, applicationName: 'Quicktasktic', applicationVersion: version),
              ),
            ]),
            Center(child: Text('© 2026 $developer', style: TextStyle(color: p.muted, fontSize: 13))),
            const SizedBox(height: 24),
          ]),
        ),
      ),
    );
  }
}
