-- Release notes shown once after an update (MilkshaksonUI:WhatsNew) and by the
-- "What's new" button in Options. Newest first; en = English, pt = Portuguese.
-- At each release: add the new version on top (from CHANGELOG.md).
local ADDON, ns = ...

ns.NOTES = {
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
