# Módulo: Diário

Uma entrada por dia, com data, emoji, imagem de capa opcional e texto em markdown com imagens em qualquer posição.

## Endpoints

Todas as rotas exigem `Authorization: Bearer <token>` (`app/modules/diary/controllers.py`).

| Rota | Método | Descrição |
|---|---|---|
| `/diary/entries` | `GET` | Lista resumos, do mais recente para o mais antigo. Filtros: `from_date`, `to_date`, `search`, `limit` (até 100), `offset` |
| `/diary/entries` | `POST` | Cria a entrada do dia (`409` se a data já tiver uma) |
| `/diary/entries/{id}` | `GET` | Entrada completa, com o markdown |
| `/diary/entries/{id}` | `PUT` | Substitui data, emoji, capa e texto (`409` se a nova data estiver ocupada) |
| `/diary/entries/{id}` | `DELETE` | Remove a entrada e as imagens que nenhuma outra entrada usa |
| `/diary/images` | `POST` | Envia uma imagem (multipart, campo `data`, até 20 MB) e devolve `id` e `url` |
| `/diary/images/{id}` | `GET` | Bytes da imagem |
| `/diary/import` | `POST` | Importa um ou mais zips do celular (multipart, campo `data` repetido, até 200 MB por requisição) |

O calendário usa `from_date`/`to_date` com os limites do mês; a lista usa `search`, que ignora acentos e maiúsculas e também encontra datas (`25/12`).

## Imagens

Os arquivos ficam no GridFS (`diary_images`), no mesmo MongoDB. No markdown, aparecem como `![](/diary/images/<id>)`. Como a rota é autenticada, o cliente precisa enviar o token ao carregá-las. São aceitos JPEG, PNG, GIF e WebP, identificados pelo conteúdo do arquivo.

Tirar uma imagem do texto não apaga o arquivo, para que desfazer a edição continue funcionando. A limpeza acontece ao excluir a entrada.

## Importação

Cada zip contém um `.md` e as imagens numeradas. Regras (`importer.py`):

- **Data:** procurada na primeira linha do texto, no nome do `.md` e no nome do zip, nessa ordem de preferência. Se a primeira linha tiver só a data, ela sai do texto.
- **Ano:** sem ano, vale `default_year` (padrão `2026`). Um ano escrito na nota é respeitado.
- **Imagens:** mantêm a posição do texto. As que não forem citadas vão para o final, com aviso. A primeira vira capa.
- **Datas repetidas:** nunca sobrescrevem; o item volta como `skipped`.

A resposta traz o resultado de cada nota (`imported`, `skipped` ou `failed`), com `detail` e `warnings`. Um zip com problema não interrompe os demais.

## PIN

O PIN é local ao dispositivo (ver [`auth.md`](./auth.md)) e não chega à API. O bloqueio na entrada do diário é responsabilidade do frontend; no backend, o acesso é protegido pelo JWT.

## Testes

```bash
uv run pytest tests/diary/test_importer.py  # sem banco
uv run pytest tests/diary/test_diary.py     # precisa do MongoDB de teste
```
