# Continuação do lobby (para a Gemini)

Você recebe `lobby.rbxl`: o seu mapa do lobby com todos os sistemas do lobby já em Luau. Faça tudo abaixo direto nesse arquivo e, no final, publique com o seu instalador no Place 122033314086516.

- **Não recrie o lugar do zero:** acrescente ao arquivo e mantenha todos os scripts que já estão nele.
- Não renomeie pastas, scripts, tags `MM2_*` nem as peças citadas abaixo: o código procura por esses nomes.

## O que já está no arquivo

- `ReplicatedStorage.Shared.Config`:
  - `LobbyConfig` (substituiu o seu: tempos, prêmios, mapas, tags)
  - `Itens` (24 facas e revólveres, raridades, 4 baús com chances)
- `ReplicatedStorage.Shared.Modules.Modelos`: modelos 3D dos itens feitos de peças.
- `ReplicatedStorage.Shared.StudUI`: kit de interface MIT (Stud UI).
- `ServerScriptService.Server.Main` (Script): cria `ReplicatedStorage.LobbyRemotos` (`Acao`, `Aviso`) ao rodar e liga os serviços em `Server.Services`:
  - `Dados`: ProfileStore, DataStore `LobbyJogadores_v1`, 500 moedas iniciais, recompensa diária
  - `Rodada`: votação pisando nos `MM2_VotePad`
  - `Baus`: prompt "Ver baú" nos `MM2_CratePad`
  - `Trocas`: mesas `MM2_TradePad`
  - `Placares`: OrderedDataStores e pódio
  - `Obby`: largada, etapas e chegada
  - `Segredos`: passagem secreta
  - `Assentos`: bancos
- `StarterPlayerScripts.Client.UI.LobbyUI` (LocalScript, com o módulo `Telas`): HUD, loja de baús com roleta, inventário, troca, diária, segredos, avisos e tirolesa. Foi testada num simulador. O servidor ainda **nunca rodou no Roblox**.

## O que falta fazer

1. **Revisar o código.** Leia os scripts e corrija qualquer erro que encontrar (o servidor nunca rodou no Roblox).
   - Se você puder rodar o jogo, o Output deve mostrar `[Lobby] serviços prontos`. Corrija todo erro ou `warn` que começar com `[Lobby]`.
   - Se não puder, publique mesmo assim: o dono testa no celular, onde digitar `/console` no chat abre o Developer Console com os erros do servidor (aba Server).

2. **Passagem secreta** (hoje aparece `[Lobby] passagem secreta não encontrada no mapa`). Monte com estes nomes exatos:
   - **Estante:** em `Workspace.Lobby.SecretDetectiveRoom`, junte num Model `EstanteSecreta` as peças da estante do porão (`BookcaseBack`, `BookcaseUpright`, `Book_*`, perto de x -31, z -78 a -64).
     - Coloque `PrimaryPart` e deixe tudo Anchored.
     - Um dos livros vira a peça `LivroSecreto` (capa vermelha). O servidor põe nele o prompt "Puxar".
     - Ao abrir, o servidor move o Model 1,6 studs em -X e depois 6,6 studs em +Z. Atrás dela abra uma porta na parede do porão (`CellarWallE`), em z -77,5 a -72,5 e y -14 a -6.
     - A estante fica aberta enquanto houver alguém em x -34,5 a -26,5, z -78,5 a -71, y < -4. Se a sua porta ficar em outro lugar, ajuste esses números em `Services.Segredos`.
   - **Pasta `Workspace.Lobby.PassagemSecreta`** com:
     - um túnel da porta até embaixo da torre do relógio;
     - `AlavancaTunel`: alavanca dentro do túnel que abre a estante por trás;
     - `AlavancaElevador`: alavanca na sala embaixo da torre; leva ao alto;
     - `ChegadaCampanario`: peça no alto da torre onde o jogador chega;
     - `AlcapaoCampanario`: alçapão no alto para descer;
     - `ChegadaTunel`: peça embaixo, onde o jogador chega ao descer;
     - `TirolesaInicio`: peça na beira do campanário com dois atributos Vector3, `De` (começo da corda) e `Ate` (fim da corda no pátio, cerca de 7,6 studs acima do chão e com caminho livre).
   - Desenhe a corda visível entre `De` e `Ate` (Beam ou peça fina). O cliente pendura o jogador 4,5 studs abaixo dela.
   - Uma peça `BelfryBell` (o sino) dentro de `Workspace.Lobby` toca quando alguém chega ao alto.

3. **Bancos.** Em cada um dos 8 bancos (`Workspace.Lobby.Architecture.Benches`, peças `SeatCollider`), ponha 2 peças da classe `Seat` na altura do assento.
   - Use `CanTouch = false` (só senta pelo prompt "Sentar").
   - Coloque a tag `Lobby_Assento` (CollectionService).

4. **Gráficos** (pensando em celular):
   - Lighting com Technology Future, fim de tarde, Atmosphere, Bloom leve, ColorCorrection e SunRays.
   - Água e partículas na fonte, vaga-lumes no jardim.
   - Sons de ambiente da biblioteca do Roblox: fonte 9120557577, grilos 9112764573.

5. **Interface.** Não use imagens geradas por IA. A interface já está pronta no estilo de bloquinhos. Se mudar algo, mexa em `Telas`.

## Teste depois de publicar (o dono faz no celular)

- [ ] Entrar dá 500 moedas no HUD.
- [ ] "Ver baú" abre a loja.
- [ ] Comprar gira a roleta e o item aparece no inventário.
- [ ] Equipar funciona.
- [ ] Recompensa diária paga.
- [ ] Duas pessoas nas mesas de troca abrem a troca; confirmar troca os itens; sair cancela.
- [ ] Pisar nos botões do palco vota; o quadro conta o tempo.
- [ ] Obby: completar dá prêmio (a cada 5 min) e cair volta à etapa.
- [ ] Livro → estante abre → túnel → elevador → campanário → tirolesa até o pátio; cada segredo paga uma vez.
- [ ] Sentar nos bancos.
- [ ] Sair e entrar de novo mantém moedas e itens.
- [ ] No celular, nada do HUD fica embaixo do analógico nem do botão de pular.
