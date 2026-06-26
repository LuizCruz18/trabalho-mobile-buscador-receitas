import 'package:flutter/material.dart';
import 'package:buscador_receitas/service/receita_service.dart';

class BuscaReceitaPage extends StatefulWidget {
  const BuscaReceitaPage({super.key});

  @override
  State<BuscaReceitaPage> createState() => _BuscaReceitaPageState();
}

class _BuscaReceitaPageState extends State<BuscaReceitaPage> {
  String? campoBusca;
  final apiService = ReceitaApiService();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text("Buscador de Receitas"),
        backgroundColor: Colors.orange[700],
        centerTitle: true,
      ),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            TextField(
              decoration: InputDecoration(
                labelText: "Digite o prato (Ex: Frango, Pizza, Carne)",
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                filled: true,
                fillColor: Colors.white,
              ),
              onSubmitted: (value) {
                setState(() {
                  campoBusca = value;
                });
              },
            ),
            const SizedBox(height: 15),
            Expanded(
              child: FutureBuilder(
                future: apiService.buscarReceita(campoBusca),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (snapshot.hasError) {
                    return Center(child: Text("Erro: ${snapshot.error}"));
                  }

                  if (snapshot.data == null ||
                      snapshot.data!["meals"] == null) {
                    return const Center(
                      child: Text(
                        "Nenhuma receita encontrada. Digite um prato válido.",
                      ),
                    );
                  }

                  List receitas = snapshot.data!["meals"];

                  return ListView.builder(
                    itemCount: receitas.length,
                    itemBuilder: (context, index) {
                      var prato = receitas[index];
                      return Card(
                        elevation: 4,
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Image.network(
                              prato["strMealThumb"] ?? '',
                              height: 200,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                            Padding(
                              padding: const EdgeInsets.all(10.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    prato["strMeal"] ?? '',
                                    style: const TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Row(
                                    children: [
                                      Chip(
                                        label: Text(prato["strCategory"] ?? ''),
                                        backgroundColor: Colors.orange[100],
                                      ),
                                      const SizedBox(width: 10),
                                      Chip(
                                        label: Text(prato["strArea"] ?? ''),
                                        backgroundColor: Colors.blue[100],
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    "Modo de Preparo:",
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    prato["strInstructions"] ?? '',
                                    maxLines: 4,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
