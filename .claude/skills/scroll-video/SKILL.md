---
name: scroll-video
description: Transforma qualquer vídeo em fundo de landing page que anda conforme a pessoa rola a página (tour de apartamento, carro passando, produto girando). Converte o vídeo com ffmpeg (computador + celular + capas), monta a página com o motor scroll-video.js (zero dependências) e testa. Use quando o usuário digitar /scroll-video, pedir "vídeo no scroll", "vídeo que anda com o scroll", "scroll scrubbing", "landing estilo Apple/arquiteto/carro com vídeo", ou mandar um vídeo para virar landing page. Também serve sem vídeo: busca um no Pexels.
---

# Scroll Video

O vídeo fica preso na tela (`position: sticky`) e o scroll define o `currentTime`. O MP4 é baixado
inteiro para a memória e codificado com keyframe a cada 8 quadros: a busca leva 0–7 ms, em 1080p,
decodificada por hardware. Celular em pé recebe uma versão vertical leve (3–5 MB).

```
SV=~/.claude/skills/scroll-video/engine
```

## 1. Escolha do caminho (pergunte só se o usuário não disse)

- **Página avulsa** (padrão): HTML + CSS + o motor, numa pasta. Serve para qualquer hospedagem.
- **Pelo PageCraft**: se o usuário usa o PageCraft (skill `pagecraft`), o efeito já existe lá:
  Efeitos → Seção → **Vídeo no scroll** → Subir vídeo. Nesse caso abra o PageCraft na página e
  explique esses 4 cliques; não monte nada à mão.

## 2. O vídeo

- **O usuário mandou um arquivo**: use-o. Bom para o efeito = câmera andando, lenta, contínua,
  sem cortes (gimbal, drone, travelling). Vídeo com cortes ou parado fica estranho: avise.
- **Sem vídeo**: busque no Pexels. A página de busca do Pexels bloqueia robôs (403); faça assim:
  1. `WebSearch` com `allowed_domains: ["pexels.com"]` (ex.: "pexels video apartment interior walkthrough")
     e pegue o ID do fim da URL (`/video/nome-do-video-7578546/` → `7578546`).
  2. Baixe pelo redirecionamento de download (funciona sem chave):
     `curl -sL -A "Mozilla/5.0" -o video.mp4 "https://www.pexels.com/download/video/7578546/"`
  3. Antes de escolher, olhe o vídeo: `ffmpeg -i video.mp4 -vf "fps=8/$(ffprobe -v error -show_entries format=duration -of csv=p=0 video.mp4),scale=320:-1,tile=4x2" -frames:v 1 folha.jpg` e leia `folha.jpg`.
  4. Credite no rodapé: `Vídeo: Pexels <ID>` com o link.
  Testados e bons: casa por dentro 7578546 e 7578552; carro esportivo 32098956 (4K) e 5309351 (detalhes).

## 3. Converter

```bash
$SV/make-video.sh entrada.mp4 pagina/media/hero.mp4 1920 30
#                 entrada     saída                 largura fps [crf=22] [início] [fim]
```
Gera `hero.mp4` (computador), `hero-m.mp4` (celular, recorte central 9:16), `hero.jpg` e `hero-m.jpg`
(capas), e imprime o `data-length` para velocidade 1×. Recorte o trecho útil com [início] [fim]:
cada segundo custa ~0,7 MB. Se o assunto sai do centro no celular, rode com `MOBILE=fit`.
Sem ffmpeg: `brew install ffmpeg` (peça ao usuário).

### Vários vídeos → um filme (capítulos)

Quando nenhum vídeo sozinho conta a história (ex.: prédio → armazém → caminhão → estrada → porto),
costure trechos num filme contínuo com dissolves, sem corte seco, que funciona rolando para os dois lados:

```bash
$SV/make-film.sh filme.mp4 4.8 0.8 graphite 'drone.mp4!r' 'armazem.mp4@6-16' doca.mp4 'estrada.mp4@0-16.5' 'porto.mp4@24-60'
#                saída     seg  fade cor     trechos: arquivo[@início-fim][!r = ao contrário]
```
Cada trecho vira um capítulo de `seg` segundos, com a mesma correção de cor (`graphite`, `warm`, `cool`, `none`).
Ele imprime o progresso 0–1 de cada capítulo: use nos `data-from`/`data-to`. Depois passe o filme
pelo `make-video.sh`. Imagem aérea cheia de detalhe pesa: se passar de ~25 MB, use crf 26
(visualmente igual). Referência: [`demos/ludi`](../../demos/ludi) (5 capítulos, CTA dentro do filme).

## 4. Montar a página

Copie `scroll-video.js` e `scroll-video.css` para a pasta da página. Estrutura:

```html
<link rel="stylesheet" href="scroll-video.css">
<section class="sv" data-src="media/hero.mp4" data-poster="media/hero.jpg"
         data-src-mobile="media/hero-m.mp4" data-poster-mobile="media/hero-m.jpg" data-length="625">
  <div class="sv-sticky">
    <div class="sv-step" data-from="-0.01" data-to="0.14">Título de abertura</div>
    <div class="sv-step" data-from="0.18" data-to="0.38">Capítulo 1</div>
    <!-- … -->
  </div>
</section>
<script src="scroll-video.js"></script>
```

- `data-length` (vh) = velocidade. Use o número que o `make-video.sh` imprimiu (1×); mais rápido =
  menor. Ou use `data-speed="1"` sem `data-length` e o motor calcula sozinho.
- `.sv-step` aparece entre `data-from` e `data-to` (0–1 do trecho). **Olhe os quadros do vídeo** e
  case cada texto com o que aparece na tela naquele momento (escada quando aparece a escada).
  Deixe ~0,04 de folga entre um passo e outro.
- `--p` (progresso) e `--load` ficam no `<section>` para barras de progresso; o evento
  `sv:progress` ({progress, time, duration}) serve para contadores e HUDs.
- Pode ter vários `.sv` na página; só o primeiro baixa na hora, os outros quando chegam perto.
- Texto sobre vídeo: sempre com gradiente por baixo (`.sv-sticky::after` com `z-index:-1`).
- Para o visual da página, siga as skills de design disponíveis (taste-skill, aura-farming,
  impeccable); este efeito só resolve o vídeo.

Referência pronta (duas landings completas): [`demos/casa-mirante`](../../demos/casa-mirante) e `rosso`.

### Vídeo como elemento do layout (o quadro muda de tamanho, posição e recorte)

Para ir além de "vídeo de fundo + texto trocando" (motor v3):
- Ponha `<div class="sv-frame">` dentro do `.sv-sticky`: o motor coloca o vídeo ali. Anime o quadro com
  `clip-path: inset(…)` (tela cheia → janela à direita → à esquerda → produto) e o vídeo com
  `transform: translate() scale()` (ponto focal e zoom). Um só `<video>`: nunca reinicia nem pisca.
- Use **um único valor** para tudo: `e.detail.smooth` do evento `sv:progress` (é o progresso que o
  vídeo está mostrando). Geometria, fundo, textos e cor da navegação = funções puras desse valor.
  Nada de transição CSS por tempo: senão o texto descola do vídeo ao rolar rápido.
- `data-timemap="0:0,0.35:0.4,0.39:0.47,0.51:0.51,…"` cria pausas (o vídeo anda devagar num trecho)
  e segura o último quadro no fim (`0.93:1,1:1`).
- `data-reduced="static"`: com reduced motion o vídeo nem baixa; a página mostra os capítulos como
  composições estáticas (`.sv-static`, uma imagem por capítulo).
- Falha do vídeo: o section ganha `.is-failed` e o evento `sv:error` → troque por fotos dos capítulos.
- O motor já cuida de: abrir/recarregar no meio (vai direto ao quadro certo), redimensionar a janela
  no meio (mantém o mesmo ponto do filme) e a barra do celular (não mexe no scroll).
Referência completa com testes: [`demos/origin`](../../demos/origin) (keyframes DESK/MOB no fim do HTML).

## 5. Testar antes de entregar

Sirva a pasta (`python3 -m http.server 8787 --bind 127.0.0.1`, fora do sandbox) e confira com
screenshots em vários pontos do scroll, no desktop (1440×900) e no celular (390×844): o vídeo muda
de quadro, os textos entram na hora certa, a versão de celular carrega. O Safari é o navegador mais
exigente com vídeo: o servidor de produção precisa responder `Range` (qualquer CDN/hospedagem
estática responde; o `http.server` do Python não, mas o motor baixa o arquivo inteiro e não depende disso).

## Ao entregar

Diga: onde está a pasta, o tamanho dos vídeos (computador/celular) e que a pasta `media/` sobe junto
com o HTML. Mostre como mudar a velocidade (`data-length`).

## Objetos "3D" por cima da página (vídeo com transparência)

Um objeto filmado (xícara girando, tênis no giratório, garrafa) recortado do fundo e flutuando sobre
o layout, girando conforme o scroll. O Safari não tem WebM transparente, então o formato é **MP4
empilhado**: cor em cima, máscara embaixo, montado num canvas WebGL pelo motor.

```bash
node $SV/make-alpha.mjs objeto.mp4 media/cup.mp4 --key warm --track --circle --disk 5 --size 900 --crop 1.12 --shadow 0 --start 10.5
#   --key green|blue|warm|brown   fundo a tirar (warm = objeto quente em fundo frio; brown = grão em fundo claro)
#   --track    segue o objeto (centro suavizado)     --clean / --erode N   tira ilhas / auréola
#   --circle --disk N   objeto redondo visto de cima: borda = círculo ajustado (contorno liso, sem alça)
#   --still t saida.png  um quadro como PNG transparente (sprites: grãos, folhas…)
```
Depois converta a capa/sprites para WebP (`cwebp -q 84 -alpha_q 92`): ~10× menor que PNG.

```html
<section class="sv" data-alpha="stacked" data-src="media/cup.mp4" data-poster="media/cup.webp" …>
  <div class="sv-sticky"> … <div class="cup"><div class="sv-frame"></div></div> … </div>
</section>
```
- Sombra: `filter: drop-shadow()` num pai que NÃO gira (sombra embutida giraria junto).
- Profundidade: tudo deriva de `e.detail.smooth` (sv:progress); camadas com z-index trocado por
  `sin(ângulo)` dão a órbita "3D". A capa transparente fica se o vídeo/WebGL falhar.
- **Confira o recorte em tamanho real** (composição sobre fundo claro E escuro) antes de montar a
  página: borda serrilhada só aparece grande. Se o chroma não separa (esmalte parecido com o fundo),
  troque a borda por geometria (`--disk`) em vez de insistir no key.
Referência: [`demos/torra`](../../demos/torra).
