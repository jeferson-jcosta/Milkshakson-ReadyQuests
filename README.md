# 📜 Milkshakson - Ready Quests

> **Quest tracker for WoW: Forever built around what you can turn in right now** — easiest turn-in first, rewards and upgrades at a glance, one-click routes.

![WoW: Forever](https://img.shields.io/badge/WoW-Forever%201.60.1-orange) ![License: MIT](https://img.shields.io/badge/license-MIT-blue) ![Languages](https://img.shields.io/badge/lang-English%20%7C%20Portugu%C3%AAs-green)

## 🗂️ Tabs
- **Ready:** complete quests, easiest turn-in first.
- **Active:** quests in progress with their objectives (`Wolves slain: 4/8`), nearest first.
- **Zone** and **All:** the zone you are in, or your whole log with the count (`28/40`).
- Every tab is an icon with its count (name on hover).
- **Class** and **Professions**: your class quests, and your profession quests grouped by profession.

## 🎁 Rewards at a glance
- `Lv+` when the turn-in levels you up, XP and gold.
- Item icons with a **green arrow on upgrades** (Pawn, GearQuest Forever or item level).
- **Gold icon** on rewards that are not an upgrade but are worth good money (vendor price, or the Auction House price with Auctionator).

## 🧭 Where to go
- Tags for turn-ins inside a **dungeon** or **cave**, group quests and **quest chains** (`Chain 2/4`).
- Click a quest to travel there (Shortest Path Forever, TomTom or the game's tracking); **Route** goes through every turn-in, nearest first.
- **Quest partners** (beta): players on the same quest near you, with Invite / Whisper.
- **Use button** on a quest's row for its usable item, also for a bag item the quest names (the Videre Elixir in "Meet at the Grave").
- **Abandon a quest, clean the bags:** a list of that quest's items still in your bags, each with Delete (two clicks); a quest icon on the bags lists the quest items no quest in your log uses.

## 🎨 Your way
- Replaces the game's, Questie's, QuestMaster's and EllesmereUI's trackers (one option each).
- Resizable, movable, **Alliance / Horde** colors, **What's new** after each update, English and Português.

## 🤝 Fair play
This addon follows the game's rules: it only shows what the game already tells you, and every action needs your own click. No automation, no unfair advantage: play fair and respect the other players.

## ⌨️ Commands
| Command | |
| --- | --- |
| `/rq` (`/mrq`) | show / hide |
| `/rq route` | plan the route |
| `/rq config` | options |
| `/rq help` | all commands |

Every command is also a button in the addon's window or options page (Options > AddOns > Milkshakson).

## 🔌 Optional integrations
Shortest Path Forever, TomTom, Pawn, GearQuest Forever, Auctionator, Questie, QuestMaster, EllesmereUI, Forever Dungeon Journal, Quest Completist, Milkshakson-Phone. Everything works with the game alone.

**QuestieDB:** where a quest is done when the game itself does not say it. The game always comes first; without QuestieDB such a quest is listed under "Unknown location".

**Needs Forever Dungeon Journal:** whether a dungeon quest is done inside the instance or before its portal, and whether its turn-in is inside or outside (the game does not give this). Without it, the quest still shows its dungeon and the tooltip says what is missing.

## 📦 Install
CurseForge app, or download the zip from [Releases](../../releases) and extract it into `World of Warcraft\_forever_\Interface\AddOns`.

---

## 🇧🇷 Português (Brasil)

**Tracker de quests para o WoW: Forever focado no que você pode entregar agora** — entrega mais fácil primeiro, recompensas e upgrades à vista, rotas com um clique.

### 🗂️ Abas
- **Prontas:** quests completas, entrega mais fácil primeiro.
- **Andamento:** quests em progresso com os objetivos (`Lobos mortos: 4/8`), as mais perto primeiro.
- **Zona** e **Todas:** a zona onde você está, ou o log inteiro com a contagem (`28/40`).
- Cada aba é um ícone com a contagem (nome ao passar o mouse).
- **Classe** e **Profissões**: suas quests de classe, e as de profissão agrupadas por profissão.

### 🎁 Recompensas à vista
- `Lv+` quando a entrega sobe seu nível, XP e ouro.
- Ícones dos itens com **seta verde nos upgrades** (Pawn, GearQuest Forever ou nível do item).
- **Ícone de ouro** nas recompensas que não são upgrade mas valem um bom dinheiro (vendedor, ou Casa de Leilões com o Auctionator).

### 🧭 Para onde ir
- Marcas para entregas em **masmorra** ou **caverna**, quests de grupo e **cadeias** (`Chain 2/4`).
- Clique numa quest para ir até ela (Shortest Path Forever, TomTom ou o rastreio do jogo); **Rota** passa por todas as entregas, a mais perto primeiro.
- **Parceiros de quest** (beta): jogadores na mesma quest perto de você, com Convidar / Sussurrar.
- **Abandonou uma quest, limpe as bolsas:** lista os itens dela que ainda estão nas bolsas, cada um com Deletar (dois cliques); um ícone de missão nas bolsas lista os itens de missão que nenhuma missão do registro usa.

### 🎨 Do seu jeito
- Substitui o tracker do jogo, do Questie, do QuestMaster e do EllesmereUI (uma opção para cada).
- Redimensionável, móvel, cores da **Aliança / Horda**, **Novidades** a cada atualização, inglês e português.

### 🤝 Jogo limpo
Este addon segue as regras do jogo: só mostra o que o próprio jogo já informa, e toda ação precisa do seu clique. Sem automação, sem vantagem injusta: jogue limpo e respeite os outros jogadores.

**Comandos:** `/rq` (`/mrq`) mostrar / esconder · `/rq route` planejar a rota · `/rq config` opções · `/rq help` todos os comandos

---

**More Milkshakson addons for WoW: Forever / Mais addons Milkshakson:** Run Away Little Girl, Phone, Ninjas, Rivals, Trader.

MIT License · by JJC

## 🌐 Translation packs

English and Portuguese come with the addon (Options > Language; Auto follows your game client). Another language can come from a separate addon, without changing this one: it fills

```lua
MilkshaksonLocalePacks = MilkshaksonLocalePacks or {}
MilkshaksonLocalePacks["Milkshakson-ReadyQuests"] = MilkshaksonLocalePacks["Milkshakson-ReadyQuests"] or {}
MilkshaksonLocalePacks["Milkshakson-ReadyQuests"].deDE = { _name = "Deutsch", --[[ keys of Locales/enUS.lua ]] }
```

Missing keys stay in English. Named `Milkshakson-Translations`, it loads before the addon. Names of the game's things (zones, dungeons, items) always come from the game, in your client's language.
