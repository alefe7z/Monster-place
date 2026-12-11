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

## Som da água

O nó `SomDasAguas` (`audio/som_da_agua.gd`) toca `audio/agua_rio.ogg` em 3D. No ribeirão, um único som acompanha o ponto do rio mais próximo da câmera: na margem toca no volume máximo e vai diminuindo até sumir a cerca de 70 m. Fontes, lagos e poços entram com qualquer `MeshInstance3D` no grupo `agua`; o som fica na borda mais próxima da câmera e é ouvido até cerca de 28 m. A água da fonte da praça já faz parte do grupo. Os volumes e alcances podem ser ajustados no inspetor do nó.

O som usa o barramento **Ambiente** de `default_bus_layout.tres`, que também traz os barramentos **Efeitos**, **Interface** e **Música** para os próximos sons.

`agua_rio.ogg` é um trecho de 66 s (de 0:56 a 2:06) do áudio "Relaxing River Sounds - Peaceful Forest River - 3 Hours Long - HD" enviado pelo autor, convertido para mono, normalizado em −18 LUFS e com 4 s de transição entre o fim e o começo para repetir sem corte. **Licença do áudio original: a confirmar pelo autor.**

## Vento em toda a vegetação

Todas as plantas reagem ao mesmo vento, com o mesmo ritmo de rajadas. As árvores e moitas do bosque usam `vilarejo/folhas_vento.gdshader` e a grama do Terrain3D usa `terrain/grama.gdshader`, como antes. O nó `VentoNasPlantas` (`vegetacao/vento_nas_plantas.gd`) aplica `vegetacao/vento_plantas.gdshader` ao restante: a vegetação da cena do Blender (copas, troncos e flores do jardim da Casa Azul), as árvores da praça, as flores silvestres e as mudas das lavouras. O material original de cada planta (cor, textura, recorte e cor por vértice) é copiado, então o visual não muda.

Para uma planta nova balançar, coloque o nó dela no grupo `planta`. A força do vento de toda a vegetação fica em **Configurações do Projeto › Globais do Shader › `vento_forca`** (1 = normal, 0 = sem vento, 2 = vento forte). Ela também pode ser mudada no jogo com `RenderingServer.global_shader_parameter_set("vento_forca", valor)`.

O shader descobre quanto cada ponto está acima do chão pelo mapa `vegetacao/altura_chao.res`, gerado a partir do relevo. Se o terreno for muito alterado, gere o mapa de novo para a base das plantas continuar firme no chão.

## Centro dos Monstros

- Modelo enviado pelo criador (FBX + textura), convertido no Blender para `centro_monstros/centro_monstros.glb`. Os arquivos originais estão em `centro_monstros/original/` (pasta ignorada pelo Godot).
- Fica ao sul da Casa do Pomar, em (-6, 21), com a frente voltada para a estrada do leste. A posição e o terreno aplainado estão em `tools/relevo.gd` (`CENTRO_MONSTROS`). Se mudar a posição, rode `godot --headless --script res://tools/assentar_centro_monstros.gd` para refazer o chão e tirar a grama de dentro do prédio.
- **Portas:** chegue perto da entrada no modo exploração e aperte **E** para abrir ou fechar as duas folhas de vidro. Elas abrem para dentro e, fechadas, bloqueiam a passagem. Ângulo, duração e distância ficam nas propriedades do nó `CentroDosMonstros`.
- **Interior:** dá para entrar; a escada tem rampa invisível e o salão tem piso e colisão.
- **Luz:** os vidros da fachada acendem no fim da tarde junto com as janelas do vilarejo, há uma lâmpada quente na entrada e luz interna sempre acesa. Tudo segue o `CicloDiaNoite`.
- Observação: o emblema no topo lembra a Poké Ball, marca registrada da Nintendo / The Pokémon Company. Para um projeto de estudo não há problema, mas, se o jogo for publicado, troque por um emblema próprio.
