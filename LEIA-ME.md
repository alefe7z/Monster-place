# Vale do Sol • Vilarejo

Descompacte o projeto e importe `project.godot` no Godot 4.7.2. Pressione **F5** para abrir a vista do vilarejo, **Tab** para explorá-lo, **WASD** para caminhar e **M** para consultar o mapa. Use **Esc** para fechar o mapa ou voltar à vista inicial.

O vale reúne dezoito edifícios entre o núcleo e os sítios ao redor, uma praça com fonte, oito áreas de cultivo, bosques com árvores e moitas do pacote em `assets/arvores/` e o Moinho do Mirante. A ponte liga as duas margens do ribeirão. O mapa ilustrado em `vilarejo/mapa.png` usa as mesmas coordenadas do cenário.

A cena editável é `vale.tscn`. As construções do vilarejo estão em `vilarejo/ruas_e_construcoes.tscn`. O nó **Relevo** usa Terrain3D 1.1.0 para editar a topografia, as texturas do solo e a grama curta. A Casa Azul e a vegetação original vêm da cena glTF do Blender. **MundoAnime** controla a iluminação, o céu e o material animado da grama. O Proton Scatter 4.0 distribui dois grupos de seixos.

Os plugins acompanham o projeto, com seus respectivos arquivos de licença e os ajustes de compatibilidade para Godot 4.7.2 no controle de inclinação do Terrain3D e no modificador de relaxamento do Proton Scatter para OpenGL.

A iluminação usa ACES, exposição de 0,82, saturação de 1,14, bloom de 0,06 e neblina por profundidade a partir de 60 metros, sem sobreposição no céu. A distribuição da vegetação segue bosques no fundo do vale, nas margens e nos arredores do moinho.

As rochas e os seixos usam os oito modelos STL fornecidos em Rocks.zip e Stone_3_stls.zip. Foram convertidos para GLB, com base normalizada e malha simplificada, em `assets/rochas/`. Há instâncias nos caminhos e nas margens, e o Proton Scatter usa três variantes para os seixos menores. O rio tem espuma nas margens, transição de água rasa para funda e faixa de solo úmido no Terrain3D.

A grama do jogo vem de Patch of Grass. O gramado usa um recorte contínuo do FBX com distribuição e UVs originais, textura de folha, vento no shader e três níveis de detalhe no Terrain3D. Perto do jogador, cada parcela usa até 520 lâminas; as duas versões distantes preservam subconjuntos de 104 e 32 folhas. Os arquivos preparados para o jogo estão em `assets/grama/`.

As quatro pedras da cena original ao redor da Casa Azul foram substituídas nas mesmas posições por instâncias dos modelos enviados. A rocha na frente da casa usa Stone_3.

## Atualização: água e vento

O nó `Vilarejo/Ribeirão` mantém a malha curva original e usa `OceanWater.gd` + `river_water.gdshader`. A correnteza segue `UV.y` ao longo da curva. Ondulações procedurais, refração leve, cor por profundidade e espuma concentrada nas margens substituem o material de Gerstner anterior. O script oferece `get_displacement()` e `get_height()` para futuras boias; não é necessário importar texturas.

As árvores e moitas em `Vilarejo/Pomar e árvores do ribeirão` agora usam `vilarejo/folhas_vento.gdshader`. O tronco acompanha rajadas suaves e as copas têm oscilação e movimento adicional das folhas. A grama conserva seu vento anterior. As cores disponíveis no ZIP foram mantidas; 18 texturas externas ausentes em `assets/_bruto/` foram removidas da cópia recuperada para permitir abrir a cena.

## Rio: versão corrigida

A cena `vilarejo/ruas_e_construcoes.tscn` já liga o nó `Ribeirão` ao script `OceanWater.gd` e ao shader `river_water.gdshader`. O shader original enviado pelo usuário está em `extras/river_water_original.gdshader`; o arquivo da raiz contém as adaptações necessárias para a malha curva: UV longitudinal, espuma limitada às margens e sincronização do tempo com `get_height()`. Uma referência à variável `shore` antes de sua declaração fazia a versão anterior falhar na compilação; isso foi corrigido e a cena foi renderizada de novo no Godot 4.7.2.

Para receber estas alterações no seu computador, descompacte este ZIP e importe o `project.godot` desta pasta. A cópia local anterior não se atualiza automaticamente. Na cena, selecione `Vilarejo/Ribeirão` para editar os parâmetros de `OceanWater.gd`. O projeto continua configurado para o renderer Compatibility usado pela versão recuperada; o shader adaptado foi testado nele.
