# Decisoes

## Produto (todas: aguardando Nicolas)
| # | Decisao | Alternativa | Motivo | Status |
|---|---|---|---|---|
| P1 | Meta por peso (~35 ml/kg); sem peso, peso ideal por IMC 22 (1,89 m -> 2750 ml) | Meta por altura direta | Necessidade de agua depende da massa, nao da altura; altura so serve de estimativa | aguardando Nicolas |
| P2 | Meta arredondada a multiplos de 50 ml | Valor exato | Numero mais legivel | aguardando Nicolas |
| P3 | Sem campo de peso (meta so pela altura; funcao ainda aceita peso opcional, nao usado) | Campo de peso no SetupView | Nicolas decidiu: nao havera campo de peso | decidido por Nicolas |
| P4 | Lembretes distribuidos igualmente entre agora (ou hora de acordar) e hora de dormir, um por garrafa que falta; acordar 08:00 e dormir 22:00 fixos | Intervalo fixo (ex: a cada 1 h); horarios editaveis na tela | Simples e se adapta ao progresso | aguardando Nicolas |
| P5 | Botao "Desfazer" para clique errado | Sem desfazer | Evita contagem errada | aguardando Nicolas |
| P6 | Dia vira a meia-noite (calendario do aparelho) | Virada customizada (ex: 04:00) | Simplicidade | aguardando Nicolas |
| P7 | (substituida) gamificacao estava fora do MVP; agora entrou, ver P8 a P14 | - | Nicolas pediu pontos e loja | substituida |
| M1 | Mascote = Gotinha (gota) | - | - | decidido por Nicolas |
| M2 | Pontos ganhos bebendo/batendo meta sao gastos em itens da loja | - | - | decidido por Nicolas |
| M3 | Interpretacao de "comprar outro metodo": itens desbloqueaveis (skins/acessorios da Gotinha e temas de cor do app) | Comprar funcoes (ex: lembretes extras, outras metas) | Nicolas disse "comprar outro metodo"; a leitura mais simples e cosmetica. Confirmar se era isso | aguardando Nicolas |
| P8 | Pontos: +10 por garrafa, +30 ao bater a meta do dia | Pontos por ml (proporcional ao tamanho da garrafa) | Simples e previsivel; com garrafa de 300 ml rende mais por litro, o que premia pouco quem usa garrafa grande (trade-off conhecido). Ajuste em `RewardRules` | aguardando Nicolas |
| P9 | Marcos de sequencia (bonus unico): 3 dias +50, 7 dias +150, 15 dias +400, 30 dias +1000 | Bonus por dia crescente | Marco de 15 dias que o Nicolas citou existe; ritmo ~90 pontos/dia deixa a coroa (1500) em torno de 15 dias | aguardando Nicolas |
| P10 | Desfazer garrafa devolve os 10 pontos; se a meta deixa de estar batida, perde tambem o bonus de meta, o bonus de marco e o dia na sequencia (bater de novo devolve, uma vez so) | Manter bonus de meta apos desfazer | Evita ganhar bonus e depois "limpar" garrafas; liquido nunca paga duas vezes | aguardando Nicolas |
| P11 | Sequencia quebra ao passar um dia inteiro sem bater a meta. O dia de hoje sem meta ainda nao quebra (conta ate ontem) | Quebrar a meia-noite | Da tempo de bater a meta hoje sem zerar a sequencia ao abrir o app de manha | aguardando Nicolas |
| P12 | Catalogo: 6 itens a venda (Gotinha com oculos 150, boné 300, coroa 1500; temas Oceano profundo 400, Por do sol 600, Menta 800) + 2 padroes gratis (Gotinha classica, Azul agua). Equipa 1 skin e 1 tema; trocar nao perde o item | Itens consumiveis | Precos pensados para a coroa levar ~15 dias | aguardando Nicolas |
| P13 | Saldo nunca fica negativo: se ganhar, gastar e desfazer, o saldo trava em 0 e o item comprado fica (pequena brecha aceita) | Bloquear desfazer apos gastar; ou permitir saldo negativo | Mais simples e nao pune erro de clique | aguardando Nicolas |
| P14 | Navegacao: abas "Hoje" e "Loja" (a previa tinha tambem Historico e Conquistas, ainda nao feitos). Cores dos temas da loja (Oceano, Por do sol, Menta) inventadas por mim, fora da previa aprovada | Mostrar abas futuras desabilitadas | Nao mostrar o que nao existe | aguardando Nicolas |

## Tecnicas
- T1: Package Swift com `HidrataCore` (puro, so Foundation) separado de `App/`: da para testar sem Xcode e nao ha .xcodeproj possivel agora.
- T2: Calendar e relogio (`now`) injetados em `DailyProgress` e `ReminderScheduler`: testes deterministicos (UTC) e viradas de dia testaveis.
- T3: `KeyValueStorage` (protocolo) com `UserDefaultsStorage` (JSON/Codable) e `InMemoryStorage` para testes.
- T4: `GoalCalculator` (protocolo) para trocar a formula facilmente.
- T5: Parse decimal proprio (so ASCII, um separador, rejeita nan/inf/negativo) em vez de `Double(String)` ou `NumberFormatter`, que dependem de locale e aceitam "nan"/"inf". Nome so e aparado, nunca normalizado, para preservar acentos.
- T6: Progresso guarda so (dia, garrafas); ml e % sao derivados. Se o dia salvo difere de hoje, conta como zero (sem job de reset).
- T7: Lembretes agendados como notificacoes locais nao repetidas e reagendados a cada refresh (abrir app / clicar). Se o usuario nao abrir o app, os lembretes ja agendados ainda disparam.
- T8: Sem XCTest/Swift Testing na CLT, foi criado `HidrataChecks` (executavel) com os mesmos casos para validar agora. Duplicacao aceita ate o Xcode existir; depois pode-se apagar.
- T9: Meta fica fixa durante o dia por perfil; mudar perfil recria o `DailyProgress` (garrafas do dia permanecem, pois estao no storage).
- T10: `RewardsEngine.settle()` reconcilia o que foi pago hoje (um `DayLedger`) com o `DailyProgress` (fonte da verdade das garrafas), em vez de somar/subtrair eventos. E idempotente: clique, desfazer, abrir o app ou crash entre dois saves nao duplicam nem perdem pontos, e a mudanca de meta no meio do dia tambem se acerta sozinha.
- T11: Streak derivada de uma lista de dias com meta batida (`goalDays`), nao de um contador. Desfazer = remover o dia; pular dia = nao achar o dia anterior. Comparacao com `Calendar.isDate(_:inSameDayAs:)` no calendario injetado: respeita fuso local e virada de mes/ano (testado em UTC, America/Sao_Paulo, dez->jan e fim de fevereiro).
- T12: `Shop` separado do `RewardsEngine`; a loja so chama `spend(_:)` (que falha sem alterar nada se faltar saldo). Item pago = `price > 0`; os padroes (preco 0) contam como ja comprados. Equipado invalido (id sumiu do catalogo, outra categoria, nao comprado) cai no padrao. Estado em chaves `hidrata.game` e `hidrata.shop` via `KeyValueStorage`.
- T13: UI: `Theme.swift` tem `Palette` (tokens semanticos; cada um pode virar Color Set no Asset Catalog, hoje sao hex no codigo) injetada por `\.palette`; `ThemedRoot` escolhe pelo tema equipado e forca claro/escuro quando o tema so existe num esquema. Fontes `.rounded` com estilos semanticos (Dynamic Type). A fonte Nunito da previa nao foi embarcada (custo/licenca de arquivo); SF Rounded e a mais proxima.
- T14: Gotinha e `DropShape` + `Path` em caixa 120x130 (mesmas coordenadas do SVG da previa), acessorios por `skinId`. Semicirculo por curvas de Bezier (k = 0,5523 * r) em vez de `addArc`, que tem sentido horario invertido no SwiftUI. Reduzir Movimento desliga o balanco da Gotinha e a animacao do anel. Haptico: `UIImpactFeedbackGenerator` ao clicar e `notificationOccurred(.success)` ao bater a meta (guardado por `canImport(UIKit)`).
- T15: Sem Xcode, a UI foi so typechecada com `swiftc -typecheck` contra o SDK do macOS (nao iOS, e com `@State` trocado por um stub porque o plugin de macros do SwiftUI nao existe nas Command Line Tools). Nao foi executada nem vista em tela.
