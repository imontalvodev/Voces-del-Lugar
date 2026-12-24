import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:voces/borrador.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('el borrador se guarda y vuelve como estaba', () async {
    final b = Borrador(lat: 41.8, lng: -2.4, sitio: 'La fuente', titulo: 'El hielo', cosa: 'pan', paso: 3);
    await b.guardar();
    final otra = await Borrador.cargar();
    expect(otra!.sitio, 'La fuente');
    expect(otra.titulo, 'El hielo');
    expect(otra.cosa, 'pan');
    expect(otra.paso, 3);
    expect(otra.lat, 41.8);
  });

  test('lo enviado a medias se recuerda al volver', () {
    final b = Borrador(enviada: true, fotosQuitadas: ['f1'], audioIntentado: 'a', audioSubido: 'b');
    final otro = Borrador.fromJson(b.toJson());
    expect(
      [otro.enviada, otro.fotosQuitadas, otro.audioIntentado, otro.audioSubido],
      [
        true,
        ['f1'],
        'a',
        'b',
      ],
    );
    final id = otro.id;
    otro.comoNueva();
    expect(otro.id, isNot(id));
    expect([otro.enviada, otro.fotosQuitadas, otro.audioIntentado, otro.audioSubido], [false, isEmpty, null, null]);
  });

  test('«antes de» no es ese año, y las leyendas pueden ser muy viejas', () {
    expect(decadaDeEpoca('Antes de 1940'), 1939);
    expect(decadaDeEpoca('antes de los años 40'), 1939);
    expect(decadaDeEpoca('1750'), 1750);
    expect(decadaDeEpoca('hacia 1492'), 1492);
  });

  test('uno de antes de que hubiera cosas sigue por elegir la suya', () {
    Map<String, dynamic> viejo(int paso) => {'titulo': 'El hielo', 'tipo': 'oficio', 'paso': paso};
    expect(Borrador.fromJson(viejo(1)).paso, 1);
    expect(Borrador.fromJson(viejo(4)).paso, 2);
    expect(Borrador.fromJson(viejo(4)).cosa, isNull);
  });

  test('un borrador vacío o borrado no se recupera', () async {
    await Borrador().guardar();
    expect(await Borrador.cargar(), isNull);
    await Borrador(sitio: 'algo').guardar();
    await Borrador.borrar();
    expect(await Borrador.cargar(), isNull);
  });

  test('la época se entiende como la dice la gente', () {
    expect(decadaDeEpoca('Años 50'), 1950);
    expect(decadaDeEpoca('años 60'), 1960);
    expect(decadaDeEpoca('Década de 1920'), 1920);
    expect(decadaDeEpoca('en 1958, en invierno'), 1958);
    expect(decadaDeEpoca("en el 68"), 1968);
    expect(decadaDeEpoca('cuando la guerra'), isNull);
    expect(decadaDeEpoca(''), isNull);
  });

  test('con zona, el punto exacto no se guarda ni en el móvil', () {
    final j = Borrador(lat: 40.34567, lng: -3.61234, aproximado: true).toJson();
    expect([j['lat'], j['lng']], [40.35, -3.61]);
  });
}
