#!/usr/bin/env python3
"""Builds the Legroom website into docs/ (served by GitHub Pages).

    python3 tools/site/build.py

Writes docs/index.html (English) and docs/pt/index.html (Brazilian Portuguese),
plus sitemap.xml and robots.txt. Styles and effects live in docs/assets/site.css
and docs/assets/site.js. No dependencies.
"""
import hashlib
import html
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "docs")
SITE = "https://rafabitt.com.br/legroom/"
REPO = "https://github.com/rafabittt/legroom"
LATEST = REPO + "/releases/latest"
VERSION = "1.0.14"   # fallback; the page reads the latest release from the GitHub API
SIZE = "5.7 MB"
UPDATED = "2026-12-25"   # sitemap date: change it when the pages change

APPLE = '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M16.37 12.8c-.02-2.2 1.8-3.26 1.88-3.31-1.03-1.5-2.62-1.7-3.18-1.73-1.35-.14-2.64.8-3.33.8-.69 0-1.74-.78-2.87-.76-1.47.02-2.83.86-3.59 2.18-1.53 2.66-.39 6.6 1.1 8.76.73 1.06 1.6 2.24 2.73 2.2 1.1-.04 1.51-.71 2.84-.71 1.32 0 1.7.71 2.86.69 1.18-.02 1.93-1.07 2.65-2.14.84-1.23 1.18-2.42 1.2-2.48-.03-.01-2.3-.88-2.32-3.5zM14.2 6.33c.6-.73 1.01-1.75.9-2.76-.87.04-1.92.58-2.54 1.31-.56.64-1.05 1.67-.92 2.66.97.08 1.96-.49 2.56-1.21z"/></svg>'
GITHUB = '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M12 .5a11.5 11.5 0 0 0-3.64 22.41c.58.1.79-.25.79-.56v-2c-3.2.7-3.88-1.37-3.88-1.37-.52-1.33-1.28-1.69-1.28-1.69-1.05-.72.08-.7.08-.7 1.16.08 1.77 1.19 1.77 1.19 1.03 1.77 2.7 1.26 3.36.96.1-.75.4-1.26.73-1.55-2.55-.29-5.24-1.28-5.24-5.69 0-1.26.45-2.29 1.19-3.09-.12-.29-.52-1.46.11-3.05 0 0 .97-.31 3.17 1.18a11 11 0 0 1 5.77 0c2.2-1.49 3.17-1.18 3.17-1.18.63 1.59.23 2.76.11 3.05.74.8 1.19 1.83 1.19 3.09 0 4.42-2.69 5.39-5.26 5.68.41.36.78 1.06.78 2.14v3.17c0 .31.21.67.8.56A11.5 11.5 0 0 0 12 .5z"/></svg>'
STAR = '<svg viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" style="width:14px;height:14px"><path d="M12 2.5l2.9 6.1 6.6.8-4.9 4.5 1.3 6.6L12 17.3 6.1 20.5l1.3-6.6L2.5 9.4l6.6-.8z"/></svg>'
CHECK = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>'

MINI_TREE = [
    {"n": "Xcode", "s": "3.97 GB", "v": 397}, {"n": "Final Cut Pro", "s": "3.1 GB", "v": 310},
    {"n": "Chrome", "s": "1.55 GB", "v": 155}, {"n": "Blender", "s": "1 GB", "v": 100},
    {"n": "VS Code", "s": "986 MB", "v": 98}, {"n": "Docker", "s": "820 MB", "v": 82},
    {"n": "Slack", "s": "540 MB", "v": 54},
]

EN = dict(
    lang="en", path="", other="pt/", other_label="Português", other_hreflang="pt-BR",
    title="Legroom — free Mac cleaner, CleanMyMac alternative",
    og_locale="en_US", og_locale_alt="pt_BR",
    tm="CleanMyMac is a trademark of MacPaw. Legroom is an independent project, not affiliated with MacPaw.",
    shot_prefix="Legroom screenshot:",
    desc="Free, open-source Mac cleaner. See what's taking up space, clear caches safely and uninstall apps completely. No subscription. Files go to the Trash.",
    skip="Skip to content",
    nav=[("#tour", "The app"), ("#features", "Features"), ("#principles", "Before you install"), ("#questions", "Questions")],
    star="Star", download="Download",
    eyebrow="Free, open-source Mac cleaner",
    h1='Give your Mac some <em>legroom</em>.',
    lead="Legroom is a free app that shows what's taking up space on your Mac, clears caches safely and uninstalls apps completely. Everything goes to the Trash.",
    cta="Download for Mac", cta2="View on GitHub",
    meta='Version <span data-version>{v}</span> · <span data-size>{s}</span> · macOS 14 or later · Apple silicon &amp; Intel · Signed &amp; notarized · by <a href="https://github.com/rafabittt">rafabittt</a>',
    og_alt="Legroom: Give your Mac some legroom. Free and open source, macOS 14 or later, with a preview of the disk and space freed cards",
    shot_alt="Legroom's Overview: disk health, memory, CPU with temperature, network and space freed so far",
    trust=["Signed and notarized", "Everything goes to the Trash", "No telemetry, no account", "MIT licensed"],
    f_kicker="Features", f_h="See what fills your Mac's disk, then free it up",
    map_h="A disk map you can explore", map_p="Scan the whole disk and see it as blocks and as a list. The last scan is saved, so it reopens instantly.",
    un_h="Uninstall apps completely", un_p="Legroom finds what an app leaves behind: support data, caches, preferences, launch agents, even the installer in Downloads. You review the list first.",
    un_items=[("Blender.app", "1 GB"), ("~/Library/Application Support/Blender", "864 KB"), ("…/C/org.blenderfoundation.blender", "755 MB"), ("~/Library/Caches/Blender", "504 KB"), ("~/Downloads/blender-5.3.0-macos-arm64.dmg", "360 MB")],
    un_total="to the Trash", un_total_v="2.12 GB",
    cl_h="Clean caches safely", cl_p="Caches, logs and developer leftovers your Mac rebuilds, each with a plain explanation of what it is.",
    cl_rows=[("App caches", "6.63 GB", 64, ""), ("iOS DeviceSupport", "14.39 GB", 100, "review first"), ("Xcode DerivedData", "840 MB", 18, ""), ("npm, Cargo, Gradle", "5.82 GB", 52, "")],
    more_h="Also in the app",
    more=[("Overview", "Disk health, memory, CPU temperature and network."),
          ("Clutter", "Duplicates confirmed by content, forgotten downloads and old installers."),
          ("Check-up", "Your Mac's defenses and everything that opens on its own. It shows; you decide."),
          ("Menu bar & widgets", "Your Mac at a glance, without opening the app.")],
    t_kicker="The app", t_h="Every screen answers one question", t_p="A native Mac app, in English and Portuguese. Screenshots with made-up data.",
    tabs=[("Map", "map", "Dive into folders and see exactly what takes up space."),
          ("Cleanup", "cleanup", "A conservative selection is pre-checked; the rest is your call."),
          ("Light mode", "overview-light", "Light and dark, following your Mac or your choice.")],
    p_kicker="Before you install", p_h="It shows what's there. You decide what goes.",
    steps_h="Install",
    steps=["Download it and drag Legroom to Applications.",
           "Open it. It's signed with a Developer ID and notarized, so there's no security warning.",
           "Optional: allow Full Disk Access, so the scan can read every folder. Without it, Legroom tells you what it couldn't read."],
    rules=[("Everything goes to the Trash", "Nothing is deleted for good, and Legroom never empties the Trash. Space comes back when you empty it."),
           ("Nothing runs on its own", "Every scan starts when you ask. No root helper, no login items, no background agents."),
           ("Nothing phones home", "No account, no analytics. It goes online only for the speed test, when you click it, and for update checks, which you control."),
           ("Sizes you can trust", "It counts the space files really take on disk, like <code>du</code>. The cleanup rules are open for anyone to read.")],
    faq_h="Questions",
    faq=[("Is Legroom a free alternative to CleanMyMac?", "Yes, if what you need is disk space: a disk map, safe cleanup of caches and leftovers, complete app uninstall, duplicates and large files. Legroom is free and open source (MIT), with no subscription. CleanMyMac is a paid app from MacPaw, sold as a subscription or a one-time purchase (see MacPaw's store, checked December 2026). Legroom is not affiliated with MacPaw.", ("MacPaw store", "https://macpaw.com/store/cleanmymac")),
         ("What's taking up space on my Mac?", "System Settings › General › Storage shows the total for each category. To see the folders and files behind those numbers, scan the disk with Legroom: the Map shows everything it can read as blocks and as a list, largest first.", ("How to check storage, from Apple", "https://support.apple.com/en-us/102624")),
         ("Can it clear System Data?", "Part of it. System Data is where macOS counts files that don't fit any other category. Legroom shows the caches, logs and developer leftovers in your user folder, says what each one is and lets you choose what goes to the Trash. It never moves macOS's own files, and it doesn't handle Time Machine snapshots."),
         ("How do I uninstall an app completely on a Mac?", "Dragging an app to the Trash removes the app itself, but its caches, preferences and support files can stay behind. In Legroom, open Apps, choose the app and click Uninstall: it lists the app and the leftovers it found, and you review them before they go to the Trash."),
         ("Is it really free?", "Yes. No trial, no subscription, no in-app purchases. The code is on GitHub under the MIT license."),
         ("Is it safe?", "Legroom never deletes anything permanently: everything goes to the Trash, where you can put it back. You see the full list before anything moves."),
         ("Will it make my Mac faster?", "That's not what it promises. Legroom frees disk space and shows how your disk, memory and processor are doing. It has no speed booster and no scary warnings."),
         ("Why does it ask for Full Disk Access?", "macOS hides some folders (Mail, Messages, some app containers) from every app. With Full Disk Access the scan is complete. On macOS 27.3 or later you can allow only some folders: Legroom measures what it can open and marks the rest as No Access."),
         ("Why isn't it on the Mac App Store?", "The App Store requires the sandbox, which makes a full disk scan, the process list and complete uninstalls impossible.")],
    o_h="Free, and the code is open", o_p="MIT-licensed. Read it, report a problem or help build it.",
    o_cta="Download for Mac", o_cta2="See the code on GitHub",
    foot_made='Developed in Brazil by <a href="https://github.com/rafabittt">Rafael Bittencourt (@rafabittt)</a>.', foot_links=[("GitHub", REPO), ("Releases", REPO + "/releases"), ("Issues", REPO + "/issues"), ("License", REPO + "/blob/main/LICENSE"), ("More free apps", "https://rafabitt.com.br/")],
)

PT = dict(
    lang="pt-BR", path="pt/", other="", other_label="English", other_hreflang="en",
    title="Legroom — limpador de Mac grátis, alternativa ao CleanMyMac",
    og_locale="pt_BR", og_locale_alt="en_US",
    tm="CleanMyMac é marca da MacPaw. O Legroom é um projeto independente, sem relação com a MacPaw.",
    shot_prefix="Tela do Legroom:",
    desc="Limpador de Mac grátis e open source. Veja o que ocupa espaço, limpe caches com segurança e desinstale apps por completo. Sem assinatura.",
    skip="Pular para o conteúdo",
    nav=[("#tour", "O app"), ("#features", "Recursos"), ("#principles", "Antes de instalar"), ("#questions", "Perguntas")],
    star="Star", download="Baixar",
    eyebrow="Limpador de Mac grátis e open source",
    h1='Seu Mac com <em>folga</em> de novo.',
    lead="O Legroom é um app grátis que mostra o que ocupa espaço no Mac, limpa caches com segurança e desinstala apps por completo. Tudo vai para o Lixo.",
    cta="Baixar para Mac", cta2="Ver no GitHub",
    meta='Versão <span data-version>{v}</span> · <span data-size>{s}</span> · macOS 14 ou mais recente · Apple silicon e Intel · Assinado e notarizado · by <a href="https://github.com/rafabittt">rafabittt</a>',
    og_alt="Legroom: Give your Mac some legroom. Grátis e open source, macOS 14 ou mais recente, com uma prévia dos cartões de disco e de espaço liberado",
    shot_alt="Resumo do Legroom: saúde do disco, memória, processador com temperatura, rede e espaço já liberado",
    trust=["Assinado e notarizado", "Tudo vai para o Lixo", "Sem telemetria, sem conta", "Licença MIT"],
    f_kicker="Recursos", f_h="Veja o que ocupa o disco do Mac e libere espaço",
    map_h="Um mapa do disco para explorar", map_p="Leia o disco inteiro e veja em blocos e em lista. A última leitura fica salva e reabre na hora.",
    un_h="Desinstale apps por completo", un_p="O Legroom acha o que o app deixa para trás: dados, caches, preferências, agentes de inicialização, até o instalador em Downloads. Você revisa a lista antes.",
    un_items=[("Blender.app", "1 GB"), ("~/Library/Application Support/Blender", "864 KB"), ("…/C/org.blenderfoundation.blender", "755 MB"), ("~/Library/Caches/Blender", "504 KB"), ("~/Downloads/blender-5.3.0-macos-arm64.dmg", "360 MB")],
    un_total="para o Lixo", un_total_v="2,12 GB",
    cl_h="Limpe caches com segurança", cl_p="Caches, logs e restos de ferramentas que o Mac refaz, cada um com uma explicação simples do que é.",
    cl_rows=[("Caches dos apps", "6,63 GB", 64, ""), ("DeviceSupport do iOS", "14,39 GB", 100, "revise antes"), ("DerivedData do Xcode", "840 MB", 18, ""), ("npm, Cargo, Gradle", "5,82 GB", 52, "")],
    more_h="Também no app",
    more=[("Resumo", "Saúde do disco, memória, temperatura do processador e rede."),
          ("Bagunça", "Duplicados confirmados pelo conteúdo, downloads esquecidos e instaladores antigos."),
          ("Check-up", "As defesas do Mac e tudo o que abre sozinho. Ele mostra, você decide."),
          ("Barra de menus e widgets", "Seu Mac de relance, sem abrir o app.")],
    t_kicker="O app", t_h="Cada tela responde a uma pergunta", t_p="Um app nativo do Mac, em português e inglês. Prints com dados inventados.",
    tabs=[("Mapa", "map", "Entre nas pastas e veja exatamente o que ocupa espaço."),
          ("Limpeza", "cleanup", "Uma seleção conservadora vem marcada; o resto é com você."),
          ("Tema claro", "overview-light", "Claro e escuro, acompanhando o Mac ou do jeito que você preferir.")],
    p_kicker="Antes de instalar", p_h="Ele mostra o que tem. Você decide o que sai.",
    steps_h="Instalação",
    steps=["Baixe e arraste o Legroom para Aplicativos.",
           "Abra. Ele é assinado com Developer ID e notarizado, então não aparece aviso de segurança.",
           "Opcional: libere o Acesso Total ao Disco, para a leitura alcançar todas as pastas. Sem ele, o Legroom avisa o que não conseguiu ler."],
    rules=[("Tudo vai para o Lixo", "Nada é apagado de vez, e o Legroom nunca esvazia o Lixo. O espaço volta quando você esvaziar."),
           ("Nada roda sozinho", "Toda leitura começa quando você pede. Sem processo como root, sem itens de login, sem agentes em segundo plano."),
           ("Nada sai do seu Mac", "Sem conta, sem análise de uso. Só se conecta para o teste de velocidade, quando você clica, e para procurar atualizações, do jeito que você escolher."),
           ("Tamanhos de verdade", "Ele conta o espaço que os arquivos ocupam mesmo no disco, como o <code>du</code>. As regras de limpeza são abertas para qualquer pessoa ler.")],
    faq_h="Perguntas",
    faq=[("O Legroom é uma alternativa gratuita ao CleanMyMac?", "Sim, se o que você precisa é de espaço em disco: mapa do disco, limpeza segura de caches e restos, desinstalação completa de apps, duplicados e arquivos grandes. O Legroom é grátis e open source (MIT), sem assinatura. O CleanMyMac é um app pago da MacPaw, vendido por assinatura ou em compra única (veja a loja da MacPaw, conferido em dezembro de 2026). O Legroom não tem relação com a MacPaw.", ("Loja da MacPaw", "https://macpaw.com/store/cleanmymac")),
         ("O que está ocupando espaço no meu Mac?", "Em Ajustes do Sistema › Geral › Armazenamento você vê o total de cada categoria. Para ver as pastas e os arquivos por trás desses números, leia o disco com o Legroom: o Mapa mostra tudo o que ele consegue ler, em blocos e em lista, do maior para o menor.", ("Como ver o armazenamento, pela Apple", "https://support.apple.com/pt-br/102624")),
         ("Ele limpa os Dados do Sistema?", "Uma parte. Dados do Sistema é onde o macOS conta os arquivos que não cabem em nenhuma outra categoria. O Legroom mostra os caches, logs e restos de ferramentas da sua pasta de usuário, explica o que é cada um e deixa você escolher o que vai para o Lixo. Ele nunca move arquivos do próprio macOS e não cuida dos snapshots do Time Machine."),
         ("Como desinstalar um app por completo no Mac?", "Arrastar o app para o Lixo remove o app, mas caches, preferências e dados de suporte podem ficar para trás. No Legroom, abra Apps, escolha o app e clique em Desinstalar: ele lista o app e as sobras que encontrou, e você revisa antes de tudo ir para o Lixo."),
         ("É grátis mesmo?", "Sim. Sem teste, sem assinatura, sem compras dentro do app. O código está no GitHub, com licença MIT."),
         ("É seguro?", "O Legroom nunca apaga nada de vez: tudo vai para o Lixo, de onde você pode devolver. Você vê a lista completa antes de qualquer coisa sair do lugar."),
         ("Ele deixa o Mac mais rápido?", "Essa não é a promessa. O Legroom libera espaço em disco e mostra como estão o disco, a memória e o processador. Ele não tem acelerador nem avisos alarmistas."),
         ("Por que pede Acesso Total ao Disco?", "O macOS esconde algumas pastas (Mail, Mensagens, contêineres de apps) de todos os apps. Com o acesso, a leitura fica completa. No macOS 27.3 ou mais recente dá para liberar só algumas pastas: o Legroom mede o que consegue abrir e marca o resto como Sem permissão."),
         ("Por que não está na Mac App Store?", "A App Store exige sandbox, o que impede ler o disco inteiro, listar processos e desinstalar apps por completo.")],
    o_h="Grátis, com o código aberto", o_p="Licença MIT. Leia, avise de um problema ou ajude a construir.",
    o_cta="Baixar para Mac", o_cta2="Ver o código no GitHub",
    foot_made='Desenvolvido no Brasil por <a href="https://github.com/rafabittt">Rafael Bittencourt (@rafabittt)</a>.', foot_links=[("GitHub", REPO), ("Versões", REPO + "/releases"), ("Issues", REPO + "/issues"), ("Licença", REPO + "/blob/main/LICENSE"), ("Mais apps grátis", "https://rafabitt.com.br/")],
)


def asset_v(name):
    """Short content hash, so browsers and the GitHub Pages CDN pick up changes."""
    return hashlib.sha1(open(os.path.join(OUT, "assets", name), "rb").read()).hexdigest()[:8]


def page(t):
    R = "../" if t["path"] else ""
    lang_img = "en" if t["lang"] == "en" else "pt-BR"
    e = html.escape
    canonical = SITE + t["path"]
    other_url = SITE + t["other"]
    nav = "".join(f'<a href="{h}">{e(l)}</a>' for h, l in t["nav"])
    stars_btn = f'<a class="btn btn-ghost btn-sm" href="{REPO}">{GITHUB}<span class="lbl">GitHub</span><span class="stars" data-stars hidden>{STAR}<b></b></span></a>'
    trust = "".join(f"<span>{CHECK}{e(x)}</span>" for x in t["trust"])
    un = "".join(f'<li><span class="bx"></span><span>{e(p)}</span><span class="sz">{e(s)}</span></li>' for p, s in t["un_items"])
    rows = "".join(f'<div class="row"><b>{e(n)}{f"<span class=pill>{e(tag)}</span>" if tag else ""}</b><span>{e(s)}</span><div class="bar"><i style="--w:{w}%"></i></div></div>' for n, s, w, tag in t["cl_rows"])
    blocks = MINI_TREE if t["lang"] == "en" else [dict(b, s=b["s"].replace(".", ",")) for b in MINI_TREE]
    more = "".join(f"<li><b>{e(a)}</b> {e(b)}</li>" for a, b in t["more"])
    tabs = "".join(f'<button class="tab" role="tab" id="tab-{k}" aria-controls="shot-{k}" aria-selected="{"true" if i == 0 else "false"}" tabindex="{0 if i == 0 else -1}" data-caption="{e(c)}">{e(l)}</button>' for i, (l, k, c) in enumerate(t["tabs"]))
    shots = "".join(f'<div class="shot{" on" if i == 0 else ""}" role="tabpanel" id="shot-{k}" aria-labelledby="tab-{k}"><img src="{R}assets/{k}-{lang_img}.webp" alt="{e(t['shot_prefix'])} {e(l)}. {e(c)}" width="1600" height="1085" loading="lazy" decoding="async"></div>' for i, (l, k, c) in enumerate(t["tabs"]))
    steps = "".join(f"<li>{e(x)}</li>" for x in t["steps"])
    rules = "".join(f"<li>{CHECK}<div><h3>{e(a)}</h3><p>{b}</p></div></li>" for a, b in t["rules"])
    def faq_item(q, a, src=None):
        link = f' <a href="{src[1]}" rel="nofollow noopener">{e(src[0])}</a>' if src else ""
        return f"<details><summary>{e(q)}</summary><p>{e(a)}{link}</p></details>"
    faq = "".join(faq_item(*x) for x in t["faq"])
    foot = "".join(f'<a href="{u}">{e(l)}</a>' for l, u in t["foot_links"])
    # No rating or review here: only add one if it's real and shown on the page.
    ld = json.dumps({"@context": "https://schema.org", "@graph": [{
        "@type": "SoftwareApplication", "@id": SITE + "#app", "name": "Legroom", "softwareVersion": VERSION, "isAccessibleForFree": True,
        "operatingSystem": "macOS 14 or later", "applicationCategory": "UtilitiesApplication",
        "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"},
        "description": t["desc"], "url": canonical, "downloadUrl": LATEST,
        "fileSize": SIZE.replace(" ", ""), "featureList": [t["map_h"], t["cl_h"], t["un_h"]] + [f"{a}: {b}" for a, b in t["more"]],
        "license": "https://opensource.org/licenses/MIT", "sameAs": REPO, "inLanguage": ["en", "pt-BR"],
        "image": SITE + "assets/og.png", "screenshot": [f"{SITE}assets/{k}-{lang_img}.webp" for k in ("overview", "map", "cleanup")], "author": {"@type": "Person", "name": "Rafael Bittencourt", "alternateName": "rafabittt", "url": "https://github.com/rafabittt"},
    }, {
        "@type": "FAQPage", "inLanguage": t["lang"],
        "mainEntity": [{"@type": "Question", "name": x[0], "acceptedAnswer": {"@type": "Answer", "text": x[1]}} for x in t["faq"]],
    }]}, ensure_ascii=False)
    return f"""<!doctype html>
<html lang="{t['lang']}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
<title>{e(t['title'])}</title>
<meta name="description" content="{e(t['desc'])}">
<meta name="robots" content="max-image-preview:large">
<link rel="canonical" href="{canonical}">
<link rel="alternate" hreflang="{t['lang']}" href="{canonical}">
<link rel="alternate" hreflang="{t['other_hreflang']}" href="{other_url}">
<link rel="alternate" hreflang="x-default" href="{SITE}">
<meta name="theme-color" content="#07070a">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Legroom">
<meta property="og:locale" content="{t['og_locale']}"><meta property="og:locale:alternate" content="{t['og_locale_alt']}">
<meta property="og:title" content="{e(t['title'])}">
<meta property="og:description" content="{e(t['desc'])}">
<meta property="og:url" content="{canonical}">
<meta property="og:image" content="{SITE}assets/og.png">
<meta property="og:image:width" content="1200"><meta property="og:image:height" content="630">
<meta property="og:image:alt" content="{e(t['og_alt'])}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="{e(t['title'])}">
<meta name="twitter:description" content="{e(t['desc'])}">
<meta name="twitter:image" content="{SITE}assets/og.png">
<link rel="icon" type="image/png" href="{R}assets/favicon.png">
<link rel="apple-touch-icon" href="{R}assets/icon-180.png">
<script>document.documentElement.classList.add("js")</script>
<link rel="stylesheet" href="{R}assets/site.css?v={asset_v("site.css")}">
<link rel="preload" as="image" href="{R}assets/overview-{lang_img}.webp" fetchpriority="high">
<script type="application/ld+json">{ld}</script>
</head>
<body>
<a class="skip" href="#main">{e(t['skip'])}</a>
<header class="nav">
  <a class="brand" href="{R if R else './'}"><img src="{R}assets/icon-180.png" alt="" width="28" height="28">Legroom</a>
  <nav class="links" aria-label="Sections">{nav}</nav>
  <a class="lang" href="{R}{t['other']}" hreflang="{t['other_hreflang']}" lang="{t['other_hreflang']}">{e(t['other_label'])}</a>
  {stars_btn}
  <a class="btn btn-primary btn-sm" href="{LATEST}" data-dl>{e(t['download'])}</a>
</header>

<main id="main">
<section class="hero" aria-labelledby="h1">
  <div class="tree" aria-hidden="true"></div>
  <div class="wrap hero-in">
    <h1 id="h1"><span class="eyebrow"><span class="dot"></span>{e(t['eyebrow'])}</span> <span class="slogan">{t['h1']}</span></h1>
    <p class="lead">{e(t['lead'])}</p>
    <div class="ctas">
      <a class="btn btn-primary" href="{LATEST}" data-dl>{APPLE}{e(t['cta'])}</a>
      <a class="btn btn-ghost" href="{REPO}">{GITHUB}{e(t['cta2'])}<span class="stars" data-stars hidden>{STAR}<b></b></span></a>
    </div>
    <p class="meta">{t['meta'].format(v=VERSION, s=SIZE if t["lang"] == "en" else SIZE.replace(".", ","))}</p>
  </div>
  <div class="stage">
    <div class="window"><img src="{R}assets/overview-{lang_img}.webp" alt="{e(t['shot_alt'])}" width="1600" height="1085" fetchpriority="high"></div>
  </div>
  <div class="wrap trust">{trust}</div>
</section>

<section id="tour" aria-labelledby="t-h">
  <div class="wrap show">
    <div class="head center"><span class="kicker">{e(t['t_kicker'])}</span><h2 id="t-h">{e(t['t_h'])}</h2><p>{e(t['t_p'])}</p></div>
    <div class="tabs" role="tablist" aria-label="{e(t['t_h'])}">{tabs}</div>
    <div class="screens">{shots}</div>
    <p class="caption" aria-live="polite">{e(t['tabs'][0][2])}</p>
  </div>
</section>

<section id="features" aria-labelledby="f-h">
  <div class="wrap">
    <div class="head"><span class="kicker">{e(t['f_kicker'])}</span><h2 id="f-h">{e(t['f_h'])}</h2></div>
    <div class="bento">
      <article class="cell split">
        <div><h3>{e(t['map_h'])}</h3><p>{e(t['map_p'])}</p></div>
        <div class="viz"><div class="mini-tree" data-items='{html.escape(json.dumps(blocks), quote=True)}' aria-hidden="true"></div></div>
      </article>
      <article class="cell">
        <h3>{e(t['cl_h'])}</h3><p>{e(t['cl_p'])}</p>
        <div class="viz rows">{rows}</div>
      </article>
      <article class="cell">
        <h3>{e(t['un_h'])}</h3><p>{e(t['un_p'])}</p>
        <div class="viz"><ul class="ulist" aria-hidden="true">{un}</ul>
        <div class="utotal"><span>{e(t['un_total'])}</span><b>{e(t['un_total_v'])}</b></div></div>
      </article>
    </div>
    <h3 class="more-h">{e(t['more_h'])}</h3>
    <ul class="more">{more}</ul>
  </div>
</section>

<section id="principles" aria-labelledby="p-h">
  <div class="wrap">
    <div class="head"><span class="kicker">{e(t['p_kicker'])}</span><h2 id="p-h">{e(t['p_h'])}</h2></div>
    <div class="before">
      <div class="steps"><h3>{e(t['steps_h'])}</h3><ol>{steps}</ol></div>
      <ul class="rules">{rules}</ul>
    </div>
  </div>
</section>

<section id="questions" aria-labelledby="faq-h">
  <div class="wrap faq">
    <div class="head center"><h2 id="faq-h">{e(t['faq_h'])}</h2></div>
    {faq}
  </div>
  <div id="open-source" class="wrap final">
    <h2>{e(t['o_h'])}</h2>
    <p>{e(t['o_p'])}</p>
    <div class="ctas">
      <a class="btn btn-primary" href="{LATEST}" data-dl>{APPLE}{e(t['o_cta'])}</a>
      <a class="btn btn-ghost" href="{REPO}">{GITHUB}{e(t['o_cta2'])}</a>
    </div>
  </div>
</section>
</main>

<footer>
  <div class="wrap foot"><span>{t['foot_made']} {e(t['tm'])}</span><nav aria-label="Footer">{foot}<a href="{R}{t['other']}" hreflang="{t['other_hreflang']}">{e(t['other_label'])}</a></nav></div>
  <div class="giant" aria-hidden="true">Legroom</div>
</footer>
<script src="{R}assets/site.js?v={asset_v("site.js")}" defer></script>
</body>
</html>
"""


def main():
    os.makedirs(os.path.join(OUT, "pt"), exist_ok=True)
    open(os.path.join(OUT, "index.html"), "w").write(page(EN))
    open(os.path.join(OUT, "pt", "index.html"), "w").write(page(PT))
    open(os.path.join(OUT, "robots.txt"), "w").write(f"User-agent: *\nAllow: /\nSitemap: {SITE}sitemap.xml\n")
    alts = "".join(f'<xhtml:link rel="alternate" hreflang="{h}" href="{SITE}{p}"/>' for h, p in (("en", ""), ("pt-BR", "pt/"), ("x-default", "")))
    open(os.path.join(OUT, "sitemap.xml"), "w").write(f"""<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">
  <url><loc>{SITE}</loc><lastmod>{UPDATED}</lastmod>{alts}</url>
  <url><loc>{SITE}pt/</loc><lastmod>{UPDATED}</lastmod>{alts}</url>
</urlset>
""")
    # GitHub Pages: serve files as-is (no Jekyll processing)
    open(os.path.join(OUT, ".nojekyll"), "w").write("")
    print("✓ docs/index.html, docs/pt/index.html")


if __name__ == "__main__":
    main()
