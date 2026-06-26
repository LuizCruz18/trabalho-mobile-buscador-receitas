import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:translator/translator.dart';
 
class ReceitaApiService {
  final String _baseUrl = "https://www.themealdb.com/api/json/v1/1/search.php?s=";
  final GoogleTranslator _translator = GoogleTranslator();
 
  // Guarda traduções já feitas (ex: "Chicken" -> "Frango") pra não
  // chamar o tradutor de novo pra mesma palavra em buscas diferentes.
  final Map<String, String> _cache = {};
 
  Future<Map<String, dynamic>> buscarReceita(String? nome, {int limite = 6}) async {
    if (nome == null || nome.isEmpty) {
      return {"meals": null};
    }
 
    try {
      // 1. Traduz o que você digitou em português para o inglês
      var termoTraduzido = await _translator.translate(nome, from: 'pt', to: 'en');
 
      final uri = Uri.parse("$_baseUrl${termoTraduzido.text}");
      final response = await http.get(uri);
 
      if (response.statusCode == 200) {
        Map<String, dynamic> dados = json.decode(response.body);
 
        // 2. Se encontrar receitas, vamos traduzir os textos para o português
        if (dados["meals"] != null) {
          List meals = dados["meals"];
          List<Map<String, dynamic>> mealsTraduzidos = [];
 
          int qtd = meals.length > limite ? limite : meals.length;
 
          for (int i = 0; i < qtd; i++) {
            var prato = meals[i];
            var pratoNovo = await _traduzirPrato(prato);
            mealsTraduzidos.add(pratoNovo);
          }
 
          return {"meals": mealsTraduzidos};
        }
 
        return dados;
      } else {
        throw Exception('Erro ao conectar à API');
      }
    } on SocketException {
      throw Exception('Sem conexão com a internet');
    } catch (e) {
      rethrow;
    }
  }
 
  // Traduz nome, categoria, área, instruções e ingredientes de um prato.
  // As 4 primeiras traduções rodam em paralelo (Future.wait) pra ser mais
  // rápido do que esperar uma por uma.
  Future<Map<String, dynamic>> _traduzirPrato(Map prato) async {
    final ingredientesOriginais = _extrairIngredientes(prato);
 
    final resultados = await Future.wait([
      _traduzir(prato["strMeal"] ?? '', de: 'en', para: 'pt'),
      _traduzir(prato["strCategory"] ?? '', de: 'en', para: 'pt'),
      _traduzir(prato["strArea"] ?? '', de: 'en', para: 'pt'),
      _traduzir(prato["strInstructions"] ?? '', de: 'en', para: 'pt'),
    ]);
 
    final nomesIngredientes = ingredientesOriginais.map((i) => i["nome"]!).toList();
    final nomesTraduzidos = await _traduzirListaJunta(
      nomesIngredientes,
      de: 'en',
      para: 'pt',
    );
 
    final ingredientesTraduzidos = List.generate(
      ingredientesOriginais.length,
      (i) => {
        "nome": nomesTraduzidos[i],
        "medida": ingredientesOriginais[i]["medida"]!,
      },
    );
 
    return {
      "strMeal": resultados[0],
      "strCategory": resultados[1],
      "strArea": resultados[2],
      "strInstructions": resultados[3],
      "strMealThumb": prato["strMealThumb"],
      "ingredientes": ingredientesTraduzidos,
    };
  }
 
  // O TheMealDB manda os ingredientes como strIngredient1..20 e
  // strMeasure1..20 em vez de uma lista, então a gente organiza isso aqui.
  List<Map<String, String>> _extrairIngredientes(Map prato) {
    final ingredientes = <Map<String, String>>[];
    for (var i = 1; i <= 20; i++) {
      final nome = prato["strIngredient$i"];
      final medida = prato["strMeasure$i"];
      if (nome != null && nome.toString().trim().isNotEmpty) {
        ingredientes.add({
          "nome": nome.toString().trim(),
          "medida": (medida ?? '').toString().trim(),
        });
      }
    }
    return ingredientes;
  }
 
  // Traduz um texto só, usando o cache se já tiver sido traduzido antes.
  Future<String> _traduzir(String texto, {required String de, required String para}) async {
    if (texto.trim().isEmpty) return texto;
 
    final chave = '$de-$para:$texto';
    if (_cache.containsKey(chave)) {
      return _cache[chave]!;
    }
 
    final resultado = await _translator.translate(texto, from: de, to: para);
    _cache[chave] = resultado.text;
    return resultado.text;
  }
 
  // Traduz uma lista de textos (ex: nomes de ingredientes) numa única
  // chamada, juntando tudo separado por quebra de linha. Isso evita fazer
  // 20 chamadas separadas pra cada ingrediente de cada receita.
  Future<List<String>> _traduzirListaJunta(
    List<String> itens, {
    required String de,
    required String para,
  }) async {
    final resultado = List<String>.filled(itens.length, '');
    final indicesPendentes = <int>[];
    final textosPendentes = <String>[];
 
    for (var i = 0; i < itens.length; i++) {
      final chave = '$de-$para:${itens[i]}';
      if (_cache.containsKey(chave)) {
        resultado[i] = _cache[chave]!;
      } else if (itens[i].trim().isEmpty) {
        resultado[i] = itens[i];
      } else {
        indicesPendentes.add(i);
        textosPendentes.add(itens[i]);
      }
    }
 
    if (textosPendentes.isEmpty) return resultado;
 
    final textoJunto = textosPendentes.join('\n');
    final traduzido = await _translator.translate(textoJunto, from: de, to: para);
    final partes = traduzido.text.split('\n');
 
    if (partes.length == textosPendentes.length) {
      for (var i = 0; i < indicesPendentes.length; i++) {
        final chave = '$de-$para:${textosPendentes[i]}';
        _cache[chave] = partes[i];
        resultado[indicesPendentes[i]] = partes[i];
      }
    } else {
      // Se a tradução não preservou as quebras de linha 1 pra 1, traduz
      // um por um (mais lento, mas garante que não embaralha os índices).
      for (var i = 0; i < indicesPendentes.length; i++) {
        resultado[indicesPendentes[i]] =
            await _traduzir(textosPendentes[i], de: de, para: para);
      }
    }
 
    return resultado;
  }
}
 