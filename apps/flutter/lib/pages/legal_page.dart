import 'package:flutter/material.dart';
import 'package:voces/ui/pagina.dart';
import 'package:voces/ui/placa.dart';

const _responsable = String.fromEnvironment('RESPONSABLE');
const _contacto = String.fromEnvironment('CONTACTO');
const _pendiente = '(pendiente de rellenar antes de publicar)';

String _dato(String valor) => valor.isEmpty ? _pendiente : valor;

typedef _Apartado = ({String titulo, List<String> parrafos});

/// La política de privacidad y las condiciones de uso.
class LegalPage extends StatelessWidget {
  const LegalPage.privacidad({super.key}) : _esPrivacidad = true;
  const LegalPage.condiciones({super.key}) : _esPrivacidad = false;

  final bool _esPrivacidad;

  @override
  Widget build(BuildContext context) {
    final puedeVolver = Navigator.canPop(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: MargenPagina(
            ancho: 720,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                EnlaceDiscreto(
                  etiqueta: puedeVolver ? 'Volver' : 'Ir al mapa',
                  onPressed: () => puedeVolver ? Navigator.pop(context) : Navigator.pushReplacementNamed(context, '/'),
                ),
                const SizedBox(height: 18),
                TituloPantalla(_esPrivacidad ? 'Privacidad' : 'Condiciones de uso'),
                const Entradilla('Última actualización: diciembre de 2026.'),
                for (final apartado in _esPrivacidad ? _privacidad() : _condiciones()) ...[
                  const SizedBox(height: 28),
                  TituloSeccion(apartado.titulo),
                  for (final parrafo in apartado.parrafos) ...[const SizedBox(height: 10), Text(parrafo)],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

List<_Apartado> _privacidad() => [
  (
    titulo: 'Quién responde de tus datos',
    parrafos: ['Responsable: ${_dato(_responsable)}', 'Contacto: ${_dato(_contacto)}'],
  ),
  (
    titulo: 'Qué guardamos',
    parrafos: [
      'De tu cuenta: el correo, el nombre y una huella de la contraseña, nunca la contraseña.',
      'De lo que cuentas: las historias, los audios, las fotos y los nombres de las personas que aparecen en ellas.',
      'De cada foto quitamos lo que lleva escondido, como el sitio y la hora en que se hizo.',
      'Del lugar: el sitio que eliges, ya sea el punto exacto o una zona de unos 800 metros. '
          'Si eliges la zona, el punto exacto no se guarda.',
      'Si activas los avisos: tus dispositivos y los lugares de los que quieres saber.',
      'Si avisas de un problema: el aviso, tu cuenta si habías entrado y, en vez de tu dirección IP, '
          'un código que no se puede deshacer. Lo que escribas se borra cuando se revisa.',
    ],
  ),
  (
    titulo: 'Para qué y con qué permiso',
    parrafos: [
      'Usamos los datos de tu cuenta, tus avisos y las denuncias para hacer funcionar el servicio.',
      'Las historias se guardan y se publican con el consentimiento de quien las cuenta o de su familia.',
    ],
  ),
  (
    titulo: 'Lo que se publica',
    parrafos: [
      'Las historias publicadas las puede ver cualquiera, con la licencia abierta que se haya elegido.',
      'Las historias que una misma cuenta sube de la misma persona se ven juntas en la página de esa persona.',
      'Si otras personas ya han copiado una historia, esas copias no se pueden recuperar.',
    ],
  ),
  (
    titulo: 'Otros servicios que intervienen',
    parrafos: [
      'El mapa lo dibuja OpenFreeMap. Al cargarlo, OpenFreeMap recibe la dirección IP de tu dispositivo.',
      'Los sitios se buscan con Nominatim, de OpenStreetMap. La búsqueda pasa por nuestro servidor.',
      'En la web, si falta alguna letra poco común, tu navegador puede descargarla de servidores de Google, '
          'que reciben tu dirección IP.',
      'Hoy solo la aplicación de Android tiene avisos. Pasan, cifrados, por la aplicación de notificaciones '
          'que hayas elegido y por su servidor (UnifiedPush). La web no tiene avisos.',
      'No hay publicidad ni herramientas de analítica, y no vendemos datos.',
    ],
  ),
  (
    titulo: 'Cuánto tiempo',
    parrafos: [
      'Guardamos los datos hasta que se borran. Las copias de seguridad pueden tardar un tiempo en desaparecer.',
    ],
  ),
  (
    titulo: 'Tus derechos',
    parrafos: [
      'Puedes ver tus datos, corregirlos, borrarlos y oponerte a su uso. Para ello, escribe al contacto.',
      'Puedes borrar tu cuenta desde «Tu cuenta».',
      'Al borrar la cuenta puedes elegir que se borren tus historias o que las publicadas se queden sin tu '
          'nombre como autor. Los nombres escritos dentro de una historia se quedan.',
      'También puedes reclamar ante la Agencia Española de Protección de Datos.',
    ],
  ),
  (
    titulo: 'Si eres de la familia',
    parrafos: [
      'Para pedir que se retire una historia, usa «Avisar de un problema» en esa historia o escribe al contacto.',
    ],
  ),
  (titulo: 'Edad mínima', parrafos: ['Para usar Voces del Lugar hay que tener al menos 14 años.']),
];

List<_Apartado> _condiciones() => [
  (
    titulo: 'Cuenta solo lo que puedas contar',
    parrafos: [
      'Publica una historia solo si tienes permiso para contarla.',
      'Sube solo fotos tuyas o que te hayan dejado usar, y con permiso de quien sale en ellas.',
      'Para usar Voces del Lugar hay que tener al menos 14 años.',
    ],
  ),
  (
    titulo: 'La licencia',
    parrafos: [
      'Quien cuenta la historia elige con qué licencia abierta se comparte.',
      'Las copias que otras personas ya hayan hecho no se pueden recuperar.',
    ],
  ),
  (
    titulo: 'Lo que no se admite',
    parrafos: ['Insultos, datos privados, publicidad, contenido de otras personas sin permiso y nada ilegal.'],
  ),
  (
    titulo: 'Revisión',
    parrafos: [
      'Unas reglas automáticas pueden retener u ocultar una historia. Una historia se oculta con tres avisos '
          'desde conexiones distintas, o con una sola petición de la familia hecha con una cuenta.',
      'Si la historia tiene fotos, también basta un aviso hecho con una cuenta por insultos o datos privados.',
      'Si la historia es tuya, puedes pedir que la revisemos escribiendo a: ${_dato(_contacto)}',
    ],
  ),
  (titulo: 'Tus historias', parrafos: ['Puedes retirar o borrar tus historias cuando quieras.']),
  (titulo: 'El servicio', parrafos: ['No podemos garantizar que el servicio esté siempre disponible.']),
  (titulo: 'El mapa', parrafos: ['Mapa de OpenFreeMap. © OpenMapTiles © OpenStreetMap.']),
  (titulo: 'Contacto', parrafos: ['Responsable: ${_dato(_responsable)}', 'Contacto: ${_dato(_contacto)}']),
];
