# Monster Place — Vale do Sol

Protótipo editável em Godot 4.7.2 do vilarejo Vale do Sol, com Terrain3D, casas, floresta, lavouras e rio animado.

**[Jogar no navegador](https://alefe7z.github.io/Monster-place/)** · [Baixar ou clonar o projeto editável](https://github.com/alefe7z/Monster-place)

A versão Web foi exportada no Godot 4.7.2 com o plugin Terrain3D. O primeiro carregamento baixa os recursos do cenário e pode demorar. Use **Tab** para explorar, **WASD** para andar e **M** para abrir o mapa.

![Captura atual do vilarejo](docs/vilarejo.png)

## Abrir no Godot

1. Clone ou baixe este repositório.
2. Importe `project.godot` no Godot 4.7.2.
3. Abra `vale.tscn` ou pressione **F5**. Use **Tab** para explorar, **WASD** para andar e **M** para abrir o mapa.

O shader de água aplicado ao rio está em `river_water.gdshader`. A cena principal usa `Vilarejo/Ribeirão` com `OceanWater.gd`.

Esta é a versão recuperada do arquivo **Vale do Sol - Vilarejo lavouras** fornecido na conversa, com a correção da água. Ela ainda não contém as adições posteriores de Charmander e ciclo de dia e noite. Algumas texturas externas de árvores não estavam no ZIP original; veja `LEIA-ME.md` para detalhes.

## Diretrizes do criador

Este é um projeto de estudo do criador alefe7z. As solicitações dele orientam o desenvolvimento. Leia [DIRETRIZES_DO_PROJETO.md](DIRETRIZES_DO_PROJETO.md) antes de editar.

## Créditos e arquivos

Os modelos e texturas incluídos vêm dos arquivos que o autor enviou para este protótipo. Os plugins em `addons/` mantêm suas próprias licenças. Veja `LEIA-ME.md` para a estrutura do projeto.
