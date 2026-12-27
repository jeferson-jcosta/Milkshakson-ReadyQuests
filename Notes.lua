-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
local ADDON, ns = ...

ns.NOTES = {
    { v = "2.20.0",
      en = {
        "**\"LFG\" menu** (right click on a quest in progress, was \"Ask for help\"): **General + Local Defense** with one click, and **Open the Group Finder** on its listing tab, where you list yourself.",
        "**Quest name in English too:** on a client that is not English, messages read \"LFG [quest] / [English name]\", so players of other languages understand (needs the optional QuestieDB).",
        "**Diagnostics:** \"LFG / Group Finder\" is new, and \"Quest places\" also shows the dungeon you are in and the quest's type.",
        "**Quests of other places under \"On this map\" inside a dungeon** (Felwood and Winterspring quests listed in The Shaper's Terrace): a quest now counts as the dungeon's only when it is filed under it, or is a dungeon quest not filed under another dungeon. The others go to their own zone, or to \"Unknown location\".",
      },
      pt = {
        "**Menu \"LFG\"** (botão direito numa quest em andamento, antes \"Pedir ajuda\"): **Geral + Defesa Local** com um clique, e **Abrir o Localizador de Grupos** na aba de anúncio, onde você se anuncia.",
        "**Nome da quest em inglês também:** num jogo que não está em inglês, as mensagens saem \"LFG [quest] / [nome em inglês]\", para jogadores de outros idiomas entenderem (precisa do QuestieDB, opcional).",
        "**Diagnóstico:** \"LFG / Localizador de Grupos\" é novo, e \"Lugares das quests\" mostra também a masmorra em que você está e o tipo da quest.",
        "Correção: **quests de outros lugares em \"Neste mapa\" dentro de uma masmorra** (quests da Selva Maleva e de Hibérnia no Terraço do Moldador): a quest só conta como da masmorra quando está no log sob o nome dela, ou é de masmorra e não está sob o nome de outra. As demais vão para a própria zona, ou para \"Local desconhecido\".",
      } },
    { v = "2.19.2",
      en = {
        "**Lua error when talking to some NPCs:** the NPC, where the game hides it (a secret value), it is no longer compared (it gave \"attempt to compare a secret string value\" Lua errors).",
      },
      pt = {
        "Correção: **erro de Lua ao falar com alguns NPCs:** o NPC, quando o jogo esconde (valor secreto), não é mais comparado (dava erro \"attempt to compare a secret string value\").",
      } },
    { v = "2.19.1",
      en = {
        "**Dungeon quests no longer under the giver's city:** a dungeon quest in progress was grouped under its quest log header, which can be only the giver's city (e.g. \"Fair Reward\" under Ironforge). It is now grouped by the dungeon only when the game says it (the quest's map pin, the game's map for the quest, or a header the game's own map list names as a dungeon); otherwise under \"Unknown location\". The \"In <dungeon>\" line follows the same rule.",
      },
      pt = {
        "Correção: **quests de masmorra não ficam mais sob a cidade de quem deu:** uma quest de masmorra em andamento era agrupada pelo cabeçalho do registro, que pode ser só a cidade de quem deu (ex.: \"Recompensa Justa\" em Altaforja). Agora fica na masmorra só quando o jogo diz (o marcador da quest no mapa, o mapa do jogo para a quest, ou um cabeçalho que a lista de mapas do próprio jogo chama de masmorra); senão em \"Local desconhecido\". A linha \"Em <masmorra>\" segue a mesma regra.",
      } },
    { v = "2.19.0",
      en = {
        "**Use button for the item a quest names:** a quest in progress without the game's own quest item button gets one on its row when an item in your bags with a \"Use:\" effect belongs to it or is named in its text (e.g. \"Meet at the Grave\" and the Videre Elixir). It is a normal button: your click uses the item, with count and cooldown.",
        "**Where to do a quest, on its own line:** \"In <place>\" under the quest name, only when the game itself places the quest in a dungeon or cave.",
        "**Options in tabs:** the settings page is grouped by subject instead of one long page.",
        "A quest filed under Un'Goro Crater no longer says \"In Sunken Temple\": only the game decides where a quest is done.",
      },
      pt = {
        "**Botão de usar o item que a quest cita:** uma quest em andamento sem o botão de item do próprio jogo ganha um na linha dela quando um item das bolsas com efeito \"Usar:\" é dela ou aparece no texto dela (ex.: \"Encontro na Sepultura\" e o Elixir Videre). É um botão normal: seu clique usa o item, com quantidade e recarga.",
        "**Onde fazer a quest, numa linha própria:** \"Em <lugar>\" embaixo do nome, só quando o próprio jogo coloca a quest numa masmorra ou caverna.",
        "**Opções em abas:** a página de configurações fica agrupada por assunto, em vez de uma página longa.",
        "Correção: uma quest da Cratera Un'Goro não diz mais \"Em Templo Submerso\": só o jogo decide onde a quest é feita.",
      } },
    { v = "2.18.0",
      en = {
        "**Abandoning a quest lists its items:** after you abandon a quest (from ReadyQuests or the game's quest log), a window shows the items of that quest still in your bags, each with a Delete button (two clicks, one stack per click). Items another quest still needs and items that start a quest are never listed.",
        "**Clean useless quest items:** a quest icon above your open backpack lists the quest items no quest in your log uses, each with Delete. Any quest that names an item keeps it off the list.",
        "**Quest items diagnostics:** Options > Diagnostics > \"Quest items\" (`/rq debug items`).",
      },
      pt = {
        "**Abandonar uma quest lista os itens dela:** depois de abandonar (pelo ReadyQuests ou pelo registro do jogo), uma janela mostra os itens daquela quest que ainda estão nas bolsas, cada um com Deletar (dois cliques, uma pilha por clique). Itens que outra quest ainda usa e itens que iniciam quest nunca aparecem.",
        "**Limpar itens de missão inúteis:** um ícone de missão acima da mochila aberta lista os itens de missão que nenhuma quest do registro usa, cada um com Deletar. Qualquer quest que cite um item tira ele da lista.",
        "**Diagnóstico de itens de missão:** Opções > Diagnóstico > \"Itens de missão\" (`/rq debug items`).",
      } },
    { v = "2.17.4",
      en = {
        "**Quests in progress shown as quests of the place where they are turned in** (Gosmologia under Ironforge): when the game marks no map spot for a quest in progress, it now goes under \"Unknown location\", without a distance, and its tooltip says the game does not mark where to do it.",
      },
      pt = {
        "Correção: **quests em andamento mostradas como se fossem do lugar de entrega** (Gosmologia em Altaforja): quando o jogo não marca no mapa onde fazer, a quest vai para \"Local desconhecido\", sem distância, e o tooltip diz que o jogo não marca o local.",
      } },
    { v = "2.17.3",
      en = {
        "**\"Action only available to the Blizzard UI\" warning:** fixed. The game’s quest tracker is just made invisible while the window is open (it stays invisible even when the game fades it back in), so the game no longer blocks its own actions because of the addon.",
        "**Quest partners:** only quests you do where you are: never dungeon or raid quests, and only quests of the zone you are in (teleporting to Stormwind no longer offers a partner for a dungeon quest done elsewhere).",
      },
      pt = {
        "Correção: o aviso \"ação disponível só para a interface da Blizzard\" não aparece mais. O tracker de quests do jogo só fica invisível enquanto a janela está aberta (continua invisível mesmo quando o jogo tenta mostrar de novo).",
        "Correção: **parceiros de quest** só para quests feitas onde você está: nunca quests de masmorra ou raide, e só quests da sua zona (ao teleportar para Ventobravo não aparece mais parceiro de uma quest de masmorra de outro lugar).",
      } },
    { v = "2.17.2",
      en = {
        "**Translation packs:** a separate addon can add a new language; the language picker lists it.",
        "**Game names:** the dungeon a quest is for and item names now come from the game, in its language (they came in English).",
      },
      pt = {
        "**Pacotes de tradução:** um addon separado pode adicionar um idioma novo; o seletor de idioma mostra ele.",
        "Correção: o nome da masmorra de uma missão e os nomes de itens agora vêm do jogo, no idioma dele (vinham em inglês).",
      } },
    { v = "2.17.1",
      en = {
        "**In progress: where to do it; ready: where to turn it in.** A dungeon quest in progress shows its dungeon (\"In Uldaman\"); once ready, \"Turn in outside\" / \"Turn in inside\". The turn-in of a quest in progress is in its tooltip.",
        "**Inside the instance or before its portal:** \"Uldaman: before the portal\" / \"Uldaman: inside\", for any dungeon. The game does not give this, so it needs **Forever Dungeon Journal** (optional) and is shown only when its text says so or names a boss of that dungeon; the tooltip shows its sentence per objective. Without it, the tooltip says what is missing.",
        "**Quest places diagnostics:** Options > Diagnostics > \"Quest places\" (`/rq debug where`) lists, per quest, what the game says about where it is.",
        "**\"This zone\" only when the game places the quest there.** The zone of a quest is now the game's own map for it (the one the world map opens for that quest). The Uldaman quests showed as Loch Modan quests (their pin is drawn on Loch Modan's map, under the border), and a quest the game gives no place for could show as \"this zone\" just because of its quest log header.",
        "**Inside a dungeon, only its quests:** a quest filed under the dungeon's name but with its map elsewhere (Replacement Phial, under Uldaman, map Arathi Highlands) no longer shows as inside.",
        "The tooltip no longer claims \"Objectives inside the dungeon\" without data.",
        "The Zone tab title inside a dungeon shows the dungeon's name (it showed \"?\").",
      },
      pt = {
        "**Em andamento: onde fazer; pronta: onde entregar.** Uma quest de masmorra em andamento mostra a masmorra (\"Em Uldaman\"); pronta, \"Entrega fora\" / \"Entrega dentro\". A entrega de uma quest em andamento fica no tooltip.",
        "**Dentro da instância ou antes do portal:** \"Uldaman: antes do portal\" / \"Uldaman: dentro\", em qualquer masmorra. O jogo não informa isso, então precisa do **Forever Dungeon Journal** (opcional), e só aparece quando o texto dele diz isso ou cita um chefe daquela masmorra; o tooltip mostra a frase dele por objetivo. Sem ele, o tooltip diz o que falta.",
        "**Diagnóstico do lugar das quests:** Opções > Diagnóstico > \"Lugar das quests\" (`/rq debug where`) lista, por quest, o que o jogo diz sobre onde ela está.",
        "Correção: **\"Esta zona\" só quando o jogo coloca a quest ali.** A zona de uma quest agora é o mapa do próprio jogo para ela. As quests de Uldaman apareciam como de Loch Modan (o ponto delas fica no mapa de Loch Modan, embaixo da divisa), e uma quest sem lugar no jogo podia aparecer como \"desta zona\" só pelo cabeçalho do log.",
        "Correção: **dentro de masmorra, só as quests dela:** uma quest no cabeçalho da masmorra mas com mapa em outro lugar (Replacement Phial, sob Uldaman, mapa Arathi Highlands) não aparece mais como de dentro.",
        "Correção: o tooltip não afirma mais \"Objetivos dentro da masmorra\" sem dado.",
        "Correção: o título da aba Zona dentro de masmorra mostra o nome dela (mostrava \"?\").",
      } },
    { v = "2.17.0",
      en = {
        "**Class and Professions tabs:** your class quests (ready / in progress) and your profession quests grouped by profession, from where the game files them in your quest log. `/rq tab class` · `/rq tab prof`.",
        "**Tabs are icons now** (Ready = yellow ?, Active = grey ?, Zone = map, All = quest book, Class, Professions) with the count beside; the name shows on hover.",
        "Fishing, cooking and first aid quests were not recognised as profession quests when you had no second primary profession.",
      },
      pt = {
        "**Abas de Classe e Profissões:** suas quests de classe (prontas / em andamento) e as de profissão agrupadas por profissão, de onde o jogo as coloca no seu log. `/rq tab classe` · `/rq tab prof`.",
        "**As abas agora são ícones** (Prontas = ? amarelo, Em andamento = ? cinza, Zona = mapa, Todas = livro, Classe, Profissões) com a contagem ao lado; o nome aparece ao passar o mouse.",
        "Correção: quests de pesca, culinária e primeiros socorros não eram reconhecidas como de profissão quando você não tinha a segunda profissão primária.",
      } },
    { v = "2.16.0",
      en = {
        "**Theme switch** in the window header (faction crest): Alliance / Horde, right click back to your faction.",
        "**Window fits your monitor** on smaller screens.",
        "**What's new** window redesigned.",
      },
      pt = {
        "**Troca de tema** no cabeçalho da janela (brasão da facção): Aliança / Horda, botão direito volta à sua facção.",
        "**A janela cabe no monitor** em telas menores.",
        "Janela de **novidades** redesenhada.",
      } },
    { v = "2.15.0",
      en = {
        "**Quest Completist** (optional): a button on the title line opens it on your zone, and zone headers show that zone's **done / total** — click to open Completist there.",
        "**Fair play notice** in Options and About: the addon follows the game's rules and every action needs your own click.",
      },
      pt = {
        "**Quest Completist** (opcional): um botão na linha do título abre ele na sua zona, e os cabeçalhos de zona mostram **feitas / total** da zona — clique para abrir o Completist nela.",
        "**Aviso de fair play** nas Opções e no Sobre: o addon segue as regras do jogo e toda ação precisa do seu clique.",
      } },
    { v = "2.14.1",
      en = {
        "**Lag fix:** in some zones the list could freeze the game for a moment. Shortest Path travel times are now worked out in the background, quest locations and rewards are no longer searched again on every quest update.",
        "Options > Route: **Travel times and nearest-first order** can be turned off.",
        "Options > Diagnostics > **Performance**: what the addon spends its time on.",
      },
      pt = {
        "**Correção de lag:** em algumas zonas a lista podia travar o jogo por um instante. Os tempos de viagem do Shortest Path agora são calculados em segundo plano, e os locais e recompensas das quests não são mais procurados de novo a cada atualização.",
        "Opções > Rota: **Tempos de viagem e ordem pelo mais perto** pode ser desligado.",
        "Opções > Diagnóstico > **Desempenho**: no que o addon gasta tempo.",
      } },
    { v = "2.14.0",
      en = {
        "**Alliance / Horde colors:** the window, its title and the partner box follow your faction (or the one you pick) — Options > Appearance. The window keeps its transparency.",
      },
      pt = {
        "**Cores da Aliança / Horda:** a janela, o título e a caixa de parceiros seguem a sua facção (ou a que você escolher) — Opções > Aparência. A janela mantém a transparência.",
      } },
    { v = "2.13.0",
      en = {
        "**Gold icon on rewards** that are not an upgrade but are worth good money (vendor price, or the Auction House price with Auctionator). Threshold in Options > List.",
        "Money shows with the coin icons, like the bags.",
        "**What's new** popup after an update (this window), also from Options.",
        "Options: changing the language changes the page right away.",
      },
      pt = {
        "**Ícone de ouro nas recompensas** que não são upgrade mas valem um bom dinheiro (preço no vendedor, ou na Casa de Leilões com o Auctionator). Valor mínimo em Opções > Lista.",
        "Dinheiro aparece com os ícones de moedas, como na bolsa.",
        "Janela de **novidades** depois de atualizar (esta), também pelas Opções.",
        "Opções: trocar o idioma muda a página na hora.",
      } },
    { v = "2.12.0",
      en = {
        "Title bar items centered on one line.",
        "Messages also go to **Milkshakson-Phone**'s Milkshakson-Addons chat when it is installed.",
        "Options > **Diagnostics** buttons.",
      },
      pt = {
        "Itens da barra de título centralizados numa linha.",
        "Mensagens também vão para o chat Milkshakson-Addons do **Milkshakson-Phone** quando instalado.",
        "Botões de **Diagnóstico** nas Opções.",
      } },
}

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, "Version") or "?"
end

function ns:ShowWhatsNew(force)
    local UI = MilkshaksonUI
    if not (UI and UI.WhatsNew) then return end
    UI:WhatsNew({ title = "Ready Quests", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), notes = ns.NOTES,
        db = ReadyQuestsDB, lang = ns.localeCode, force = force })
end

-- Options > About: the addon's description (About.lua, same text as the README / CurseForge page)
function ns:ShowAbout()
    local UI = MilkshaksonUI
    if not (UI and UI.About and ns.ABOUT) then return end
    UI:About({ title = "Ready Quests", addon = ADDON, accent = ns.Theme and ns.Theme:Get().accent, version = Version(), about = ns.ABOUT, lang = ns.localeCode })
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function()
    f:UnregisterAllEvents()
    ns:ShowWhatsNew(false)
end)
