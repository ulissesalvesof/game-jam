# Assets

Os arquivos FBX fornecidos foram copiados para `assets/models/`:

- `BaseEnemy.fbx`
- `BaseAliado.fbx`
- `LevelDesignGenerico.fbx`

A Godot importa FBX ao abrir o projeto. `BaseEnemy.fbx` e `BaseAliado.fbx` sao carregados por
`scripts/ModelSpriteRenderer.gd`, que renderiza cada modelo em um `SubViewport` 3D compartilhado.
As cenas de inimigo e aliado exibem essas texturas em `Sprite2D`; formas `Polygon2D` ficam como fallback
caso uma textura do modelo nao esteja disponivel. A logica de pistas e combate permanece 2D.

`LevelDesignGenerico.fbx` permanece como referencia de arte; o cenario de jogo ainda e 2D e nao instancia
esse modelo.

Coloque sons CC0 em `assets/audio/` e sprites/recortes em `assets/ui/`. `AudioManager` ja possui pool de 8 canais,
mas nao referencia arquivos de audio automaticamente.
