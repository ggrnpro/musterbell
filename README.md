<p align="center"><img src="release/Musterbell.png" alt="Musterbell icon" width="96" height="96"></p>
<h1 align="center">Musterbell</h1>
<p align="center">Find five-player dungeon groups with room for your role in <strong>World of Warcraft: Forever 1.60.1</strong>.</p>
<p align="center"><a href="https://github.com/ggrnpro/musterbell/releases/latest">Latest release</a> · <a href="https://github.com/ggrnpro/musterbell/issues">Report an issue</a> · <a href="#english-guide">English</a> · <a href="#russian-guide">Русский</a></p>

<a name="english-guide"></a>
<h2>English</h2>

<h3>Install</h3>
<ol>
  <li>Install <a href="https://www.curseforge.com/wow/addons/foreverlfg">ForeverLFG: Groups &amp; Quests</a> for WoW Forever. It is a required, separate add-on.</li>
  <li>Download <code>Musterbell-&lt;version&gt;.zip</code> from the <a href="https://github.com/ggrnpro/musterbell/releases/latest">latest release</a> and extract it into <code>Interface/AddOns</code> in your WoW Forever installation.</li>
  <li>Check that <code>Interface/AddOns/RogueParty/RogueParty.toc</code> exists, then enable both add-ons and log in. The folder keeps its original <code>RogueParty</code> name so that upgrades retain existing character settings and recent contacts. The AddOns list shows <strong>Musterbell</strong>.</li>
</ol>

<h3>Find a party</h3>
<ol>
  <li>Run <code>/rparty settings</code> and choose your role. Musterbell reads your class from the game. You can set your talent tree and choose whether to mention food, tactics, and DPS. Introductions and requests for an invite are always in English. Choose English or Russian independently for the interface and other automated replies.</li>
  <li>Choose your dungeons in ForeverLFG and click <strong>Find party</strong>. The search follows changes to the selected dungeons and reads fresh listings as the game delivers them. After ten seconds it offers <strong>Refresh list</strong>. Click it to request fresh results from the server.</li>
  <li>Musterbell sends introductions to eligible leaders one at a time through WoW whispers. It can answer common questions and shows unfamiliar ones in the search log. If WoW requires a click to send a whisper, use the button with the leader’s name. Musterbell rechecks the listing and role before accepting an invitation from a contacted leader. Joining a party ends the search.</li>
</ol>

<p><strong>Role priority.</strong> As DPS, you first contact groups with both a tank and a healer, then solo tanks, then groups with a tank or healer. Tanks prioritize listings with a healer, and healers prioritize listings with a tank. Within a priority tier, fuller parties come first.</p>
<p><strong>Local data.</strong> Musterbell saves your profile and recent-contact timestamps in WoW’s per-character SavedVariables. The search log stays in memory during the session, and player messages go through WoW whispers.</p>

<h3>Chat commands</h3>
<ul>
  <li><code>/rparty</code> starts or stops the search. <code>/musterbell</code> is an alias for all commands.</li>
  <li><code>/rparty settings</code> opens settings. <code>/rparty ui</code> toggles the standalone search panel. <code>/rparty log</code> prints recent activity.</li>
  <li><code>/rparty test</code> previews sample introductions and replies in your own chat. Try <code>/rparty test What spec are you?</code> for a custom phrase or <code>/rparty test solo Sure</code> for a solo organizer’s reply.</li>
</ul>

<a name="russian-guide"></a>
<h2 lang="ru">Русский</h2>
<p lang="ru">Musterbell ищет группы с местом под твою роль в подземельях на пять игроков в <strong>World of Warcraft: Forever 1.60.1</strong>.</p>

<h3 lang="ru">Установка</h3>
<ol lang="ru">
  <li>Отдельно установи обязательный аддон <a href="https://www.curseforge.com/wow/addons/foreverlfg">ForeverLFG: Groups &amp; Quests</a> для WoW Forever.</li>
  <li>Скачай <code>Musterbell-&lt;версия&gt;.zip</code> со страницы <a href="https://github.com/ggrnpro/musterbell/releases/latest">последнего релиза</a> и распакуй его в <code>Interface/AddOns</code> клиента WoW Forever.</li>
  <li>Проверь, что появился файл <code>Interface/AddOns/RogueParty/RogueParty.toc</code>, включи оба аддона и войди в игру. Имя папки <code>RogueParty</code> сохраняет настройки персонажа и недавние контакты при обновлении. В списке аддонов ищи <strong>Musterbell</strong>.</li>
</ol>

<h3 lang="ru">Поиск группы</h3>
<ol lang="ru">
  <li>Укажи роль в <code>/rparty settings</code>. Класс определяется по персонажу. В настройках можно выбрать ветку талантов и указать, стоит ли упоминать еду, тактику и урон. Первые сообщения и просьбы об инвайте всегда на английском. Язык интерфейса и остальных автоответов настраивается отдельно.</li>
  <li>Выбери подземелья в ForeverLFG и нажми <strong>Искать пати</strong>. Поиск продолжится при смене подземелья и учтёт свежие объявления по мере их поступления. Через десять секунд появится кнопка <strong>Обновить список</strong>. Нажми её, чтобы запросить новую выдачу с сервера.</li>
  <li>Аддон по очереди пишет лидерам подходящих групп в личку WoW, отвечает на знакомые вопросы и выводит остальные в журнал. Если для отправки нужен щелчок, нажми кнопку с именем лидера. Перед принятием приглашения от лидера, которому уже написали, аддон повторно проверяет объявление и роль. Вступление в группу завершает поиск.</li>
</ol>

<p lang="ru"><strong>Приоритет по ролям.</strong> Для ДД первыми идут группы с танком и хилом, затем одиночные танки, затем группы с танком или хилом. Танк ищет прежде всего объявления с хилом, а хил — с танком. При равном приоритете первыми идут более полные группы.</p>
<p lang="ru"><strong>Хранение данных.</strong> Настройки и время последних обращений к лидерам сохраняются в локальных SavedVariables персонажа. Журнал ведётся в памяти до конца сеанса, а сообщения игрокам отправляются через личный чат WoW.</p>

<h3 lang="ru">Команды в чате</h3>
<ul lang="ru">
  <li><code>/rparty</code> запускает и останавливает поиск. Вместо <code>/rparty</code> в любой команде можно писать <code>/musterbell</code>.</li>
  <li><code>/rparty settings</code> открывает настройки, <code>/rparty ui</code> показывает или скрывает отдельную панель, <code>/rparty log</code> выводит недавние действия.</li>
  <li><code>/rparty test</code> показывает примеры первых сообщений и ответов в твоём чате. Проверь свою фразу через <code>/rparty test Какой спек?</code> или реплику одиночного лидера через <code>/rparty test solo Да, давай!</code>.</li>
</ul>

<h2>Development / Разработка</h2>
<p>From the repository root, run the tests with <strong>Lua 5.1</strong> and build the ZIP with <strong>Python 3</strong>. If your Lua 5.1 executable is named <code>lua5.1</code>, use that in the test commands.</p>
<p lang="ru">Запусти тесты на <strong>Lua 5.1</strong> и сборку на <strong>Python 3</strong> из корня репозитория. Если исполняемый файл называется <code>lua5.1</code>, используй это имя в командах тестов.</p>
<pre><code>lua tests/finder_roles.lua
lua tests/messages_public.lua
lua tests/search.lua
lua tests/ui.lua
python tools/package.py</code></pre>
<p>The package version comes from <code>RogueParty/RogueParty.toc</code>. The build writes <code>release/Musterbell-&lt;version&gt;.zip</code>.</p>
<p lang="ru">Версия берётся из <code>RogueParty/RogueParty.toc</code>. Скрипт создаёт архив <code>release/Musterbell-&lt;версия&gt;.zip</code>.</p>
