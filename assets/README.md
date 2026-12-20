# Assets

Os arquivos FBX fornecidos foram copiados para `assets/models/`:

- `BaseEnemy.fbx`
- `BaseAliado.fbx`
- `LevelDesignGenerico.fbx`

A Godot importa FBX ao abrir o projeto. A cena ativa instancia `BaseEnemy.fbx` e `BaseAliado.fbx`
diretamente no mundo 3D; `scripts/Model3DUtils.gd` centraliza e normaliza os modelos e inicia a primeira
animacao importada, quando houver. As pistas, torres, projeteis e unidades agora usam coordenadas 3D,
com camera ortografica e interface 2D.

`LevelDesignGenerico.fbx` permanece como referencia visual. O modelo nao e instanciado na arena porque
sua geometria cobre as pistas quando usada como cenario; o tabuleiro 3D e montado por `GameWorld3D.gd`.

Coloque sons CC0 em `assets/audio/` e sprites/recortes em `assets/ui/`. `AudioManager` ja possui pool de 8 canais,
mas nao referencia arquivos de audio automaticamente.
