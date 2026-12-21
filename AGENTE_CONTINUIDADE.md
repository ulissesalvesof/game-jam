# Lacaios do Dia 24: guia de continuidade

Este documento descreve o estado atual do projeto para um agente que precisará continuar o desenvolvimento. Ele não substitui a inspeção do código, mas evita começar pela arquitetura ou pelos nomes errados.

## Objetivo do projeto

Tower defense 3D com pistas, aliados móveis, torres, inimigos, economia, cinco rodadas selecionáveis e chefe na rodada final. O projeto usa uma apresentação 3D com câmera ortográfica; a HUD permanece em CanvasLayer 2D.

O tema é uma defesa de porto/praia tropical contra bonecos de neve, com foco em construção por pistas e combate estilo lanes.

## Como executar

- Motor: Godot 4.8, método de renderização compatível/GL Compatibility.
- Cena principal: `res://scenes/Main.tscn`.
- Exportação desktop: executar pela cena principal no editor.
- Exportação Web: preset `Web` configura `build/web/index.html`.
- Servidor local de teste no Windows:

```powershell
cd "C:\Users\uliss\OneDrive\Documentos\game-jam"
python -m http.server 8080 --directory ".\build\web"
```

Abrir `http://127.0.0.1:8080/`.

Para exportar novamente no Windows:

```powershell
& "C:\Users\uliss\OneDrive\Ambiente de Trabalho\Godot_v4.8-stable_win64.exe" --headless --path . --export-release "Web" "build/web/index.html"
```

O build atual deve ser servido por HTTP, não por `file://`.

## Estrutura principal

### Cenas

- `scenes/Main.tscn`: monta `GameWorld3D` e `HUD`.
- `scenes/GameWorld3D.tscn`: câmera, lanes, slots, raízes de unidades/projéteis e timer.
- `scenes/HUD.tscn`: HUD, aviso inicial, pause, fim de rodada e seleção.
- `scenes/Enemy3D.tscn`, `Ally3D.tscn`, `Tower3D.tscn`, `Projectile3D.tscn`: unidades da cena ativa.

### Scripts principais

- `scripts/Main.gd`: liga sinais da HUD ao mundo.
- `scripts/GameWorld3D.gd`: tabuleiro 3D, câmera, pistas, slots, spawn, compra/posicionamento e reset.
- `scripts/HUD.gd`: interface, seleção de rodada, build, pause e controles de câmera.
- `scripts/Enemy3D.gd`: inimigos, vida, bloqueio por aliados, movimento e animação procedural.
- `scripts/Ally3D.gd`: aliados móveis, escolha de alvo e combate corpo a corpo.
- `scripts/Tower3D.gd`: torres fixas, mira, disparo, upgrade e venda.
- `scripts/Projectile3D.gd`: movimento e impacto de projétil.
- `scripts/Model3DUtils.gd`: instancia, normaliza e aplica tratamento de materiais aos modelos.
- `scripts/autoload/GameManager.gd`: estado global, moedas, vidas, timer, rodadas, hordas, pause e mute.
- `scripts/autoload/AudioManager.gd`: pool de áudio e gatilho pós-interação.

### Recursos

- `resources/TowerData.gd`: dados configuráveis das torres.
- `export_presets.cfg`: preset de exportação Web.

## Regras atuais

### Rodadas e hordas

- Existem 5 rodadas selecionáveis.
- Uma rodada dura 120 segundos.
- O timer é dividido em 5 hordas de 24 segundos para o HUD e a progressão de dificuldade.
- Zerar o timer conclui as rodadas 1–4.
- A rodada 5 possui chefe: o timer pode chegar a zero, mas não deve concluir a rodada; ela termina ao derrotar o chefe.
- Derrota por vidas deve encerrar imediatamente.
- Rodadas concluídas desbloqueiam a próxima. Rodadas já desbloqueadas podem ser rejogadas pelo menu.

Terminologia obrigatória no código e na interface:

- “rodada”: estágio selecionável no menu;
- “horda”: bloco interno de 24 segundos dentro da rodada.

O nome atual dos sinais/variáveis deve permanecer coerente com essa separação: `current_round`, `selected_round`, `unlocked_round`, `current_horde`, `horde_changed`, `round_complete`.

### Chefe

- O chefe da rodada final é representado por `Rainha.glb`.
- O chefe atual é spawnado na horda 5 da rodada 5.
- Em `GameWorld3D.gd`, `boss_spawned` evita spawn repetido.
- Inimigos comuns da rodada 5 têm aumento leve de vida, atualmente 8%.
- Ao matar o chefe, o código atual chama conclusão da rodada. A função `complete_round()` para a rodada 5 chama `win()` e `return_to_menu()`, que pode ocultar a tela de vitória; essa sequência merece revisão antes de confiar no fluxo final.

## Modelos

Os modelos do projeto estão em:

- `assets/models/`: modelos antigos/base e `colormap.png`;
- `GameJam2026-modelos/Modelos/`: modelos novos do jam.

Mapeamento atual usado pelo código:

### Aliados

- `GeradorGuerreiro.glb`: aliado “Guerreiro Gerador”.
- `BaseAliado.fbx`: aliado base rápido/leve.
- `TorreNormal-colonly.glb`: Refletor Solar.

### Inimigos

- `BonecoDeNeve.glb`: variante padrão.
- `BonecoDeNeveCorredor.glb`: variante rápida.
- `BonecoDeNeveCartola.glb`: variante tanque com cartola.
- `BonecoDeNeveCartolaCachecol.glb`: variante tanque com cachecol.
- `Rainha.glb`: chefe.
- `BaseEnemy.fbx`: fallback antigo.

O Ventilador de Praia continua com visual procedural em `Tower3D.gd`; não há modelo dedicado confirmado para ele na pasta atual.

Os modelos GLB/FBX devem ser tratados como recursos externos importados pela Godot. Não copiar modelos aleatoriamente sem conferir o import; o cache em `.godot/imported/` não deve ser editado manualmente.

## Câmera

- Câmera ortográfica 3/4 em `GameWorld3D.gd`.
- Estado de câmera: `camera_yaw`, `camera_pitch`, `camera_distance`.
- Elevação limitada no código entre 8° e 78°.
- `rotate_camera(yaw_delta, pitch_delta)` atualiza a posição orbital e chama `look_at`.
- A HUD possui um único controle arrastável `CameraDragButton`.
- O sinal `camera_rotate_requested` liga `HUD.gd` a `GameWorld3D.rotate_camera` por `Main.gd`.
- O controle deve permanecer responsivo e acima da barra de seleção; é necessário testar em diferentes resoluções Web.

## Controles atuais

- Clique esquerdo: seleciona torre/aliado e posiciona no cenário.
- Clique direito: cancela construção ou vende torre em partes do fluxo atual.
- Botões: pause, mute e seleção de unidades.
- Teclas: `pause` e `mute` configuradas no InputMap.
- Controle de câmera: arraste no botão único.

Não assumir que todos os eventos de mouse estão separados corretamente da GUI: o `GameWorld3D._unhandled_input` recebe eventos não consumidos. Alterações na HUD podem exigir ajuste de propagação para evitar construção acidental.

## Economia e combate

- Moedas iniciais: 180.
- Vida inicial da base: 20.
- Renda passiva: 12 moedas a cada 5 segundos.
- Aliado Guerreiro: custo 80.
- Aliado Base/Surfista: custo 110.
- Ventilador: custo 100.
- Refletor: custo 140.
- Inimigos rápidos: recompensa 10.
- Tanques: recompensa 24.
- Chefe: recompensa 100 no código atual.

Confirme o balanceamento antes de alterar arquivos, pois o custo e os valores podem ter sido ajustados por scripts ou cenas.

## Estado conhecido e pontos de atenção

1. O chefe da rodada 5 não usa `win()` diretamente em `_on_enemy_killed`; o código atual chama `complete_round()`, que possui uma ramificação especial de rodada 5. Revisar essa ramificação para não chamar `win()`, depois `return_to_menu()` imediatamente e esconder o resultado.
2. O timer da rodada 5 fica travado em zero quando expira. Isso foi feito para impedir conclusão automática, mas o HUD pode continuar mostrando horda/zero indefinidamente até o chefe morrer.
3. A lógica de bosses e hordas está misturada em `GameWorld3D.gd`; para manutenção, extrair configuração por rodada/horda para recursos ou uma tabela seria recomendado.
4. O modelo da torre normal pode não ser a melhor representação do Ventilador/Refletor; confirmar escala, orientação e materiais no Godot Web.
5. Alguns modelos têm texturas externas ou nomes de import com assets relacionados. Confirmar se o pacote Web inclui as texturas necessárias.
6. A HUD usa posições fixas além das ancoragens novas. A responsividade ainda precisa ser testada em resoluções menores e no GitHub Pages.
7. Os novos modelos podem não possuir animações ou podem exigir rig/AnimationPlayer. A animação atual de personagens é procedural em `Enemy3D.gd` e `Ally3D.gd`.
8. A interface de seleção de rodada está criada dinamicamente em `HUD.gd`; alterações na cena podem exigir caminhos/nomeação diferentes.

## Builds

- Build local atual: `build/web/`.
- Arquivo empacotado: `build/lacaios-dia-24-web.zip`.
- GitHub Pages anterior: `https://ulissesalvesof.github.io/game-jam/`.
- Antes de assumir que o GitHub Pages está atualizado, comparar o branch `gh-pages` com `build/web` atual; o último deploy conhecido pode não conter as alterações mais recentes.

Não publicar credenciais ou tokens no repositório. O login GitHub CLI local não faz parte do projeto.

## Próximas tarefas recomendadas

1. Revisar e corrigir o fluxo de vitória/derrota da rodada 5.
2. Testar rodada 5 com timer zerado e chefão vivo; confirmar que a partida não completa automaticamente.
3. Fazer o chefe usar o modelo Rainha e verificar escala/orientação/material.
4. Ajustar a horda 5 para inimigos comuns com +8% de vida e verificar se o chefe aparece uma única vez.
5. Extrair configurações de rodadas/hordas para um Resource/arquivo de dados.
6. Testar HUD responsiva em 1280x720 e tamanhos menores.
7. Testar o controle de câmera arrastável com mouse e tela Web.
8. Validar build Web em HTTP e atualizar GitHub Pages somente depois da validação local.

## Critérios de validação

- O projeto abre no Godot 4.8 sem erros de script.
- Uma rodada 1–4 completa ao zerar o timer.
- O menu permite repetir rodada desbloqueada e avançar após conclusão.
- Na rodada 5 o timer pode zerar sem fechar a partida.
- O chefe nasce uma única vez e a rodada conclui ao derrotá-lo.
- Derrota por vidas encerra imediatamente.
- Aliados e inimigos aparecem com os novos modelos.
- Ventilador continua procedural e Refletor usa `TorreNormal-colonly.glb`.
- O controle de câmera não atravessa o chão.
- O build Web carrega por HTTP e o ZIP contém `index.html` na raiz.

## Nota para o próximo agente

Não limpar `.godot/` ou reimportar arquivos em massa sem necessidade. Não presumir que nomes de arquivo em pastas adicionais correspondem ao uso atual; confirmar sempre os `preload()` nos scripts. Fazer mudanças cirúrgicas e rodar a menor validação Godot possível antes de exportar.
