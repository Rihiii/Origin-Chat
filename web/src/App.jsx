import { useState } from 'react';
import {
  Orbit, Compass, Plus, Mic, ArrowUpRight, Paperclip, Search,
  Settings, PanelLeftClose, Sparkles, Copy, X, SquarePen,
  MessageSquare, Layers3, Command, Clock3, Radio, ChevronDown
} from 'lucide-react';

const ideas = [
  { code: '01', title: '考えを深める', detail: '複雑なテーマをほどき、核心へ近づく', prompt: '複雑なテーマを整理して、重要な論点を一緒に考えてください。' },
  { code: '02', title: '文章を組み立てる', detail: '伝えたいことを、明確な形にする', prompt: '伝えたい内容を整理して、自然で説得力のある文章にしてください。' },
  { code: '03', title: '可能性を探る', detail: '別の視点から、新しい道筋を見つける', prompt: 'このアイデアを異なる視点から発展させる方法を考えてください。' }
];

const newId = () => globalThis.crypto?.randomUUID?.() ?? String(Date.now() + Math.random());

export default function App() {
  const [drawerOpen, setDrawerOpen] = useState(false);
  const [modelMenu, setModelMenu] = useState(false);
  const [model, setModel] = useState('Origin Architect');
  const [draft, setDraft] = useState('');
  const [messages, setMessages] = useState([]);
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchText, setSearchText] = useState('');
  const [notice, setNotice] = useState('');

  function send(value = draft) {
    const text = value.trim();
    if (!text) return;
    setMessages(current => [...current, { id: newId(), text }]);
    setDraft('');
  }

  function startNewChat() {
    setMessages([]);
    setDraft('');
    setDrawerOpen(false);
    setSearchOpen(false);
    setModelMenu(false);
  }

  function chooseModel(nextModel) {
    if (nextModel === 'Origin Oracle') {
      setModelMenu(false);
      setNotice('Origin Oracleは、Web版APIへの接続が完了してから利用できます。');
      return;
    }
    setModel(nextModel);
    setModelMenu(false);
  }

  return (
    <div className="originShell">
      <aside className="navRail">
        <button className="originEmblem" onClick={startNewChat} title="ORIGINホーム" aria-label="ORIGINホーム">
          <span className="emblemOrbit orbitOne" /><span className="emblemOrbit orbitTwo" /><span className="emblemCore">O</span>
        </button>
        <div className="railDivider" />
        <button className="railButton selectedRail" onClick={startNewChat} title="新しいセッション" aria-label="新しいセッション"><SquarePen size={19}/></button>
        <button className="railButton" onClick={() => setDrawerOpen(true)} title="セッション履歴" aria-label="セッション履歴"><Clock3 size={19}/></button>
        <button className="railButton" onClick={() => setSearchOpen(true)} title="検索" aria-label="検索"><Search size={19}/></button>
        <button className="railButton" onClick={() => setNotice('モジュール管理はモデル接続の段階で追加します。')} title="モデルモジュール" aria-label="モデルモジュール"><Layers3 size={19}/></button>
        <div className="railSpacer" />
        <button className="railButton" onClick={() => setNotice('設定画面は次の開発段階で追加します。')} title="設定" aria-label="設定"><Settings size={19}/></button>
        <div className="railVersion">O / 01</div>
      </aside>

      {drawerOpen && (
        <>
          <button className="drawerScrim" onClick={() => setDrawerOpen(false)} aria-label="履歴パネルを閉じる" />
          <aside className="sessionDrawer">
            <div className="drawerHeader">
              <div><small>ORIGIN ARCHIVE</small><b>セッション履歴</b></div>
              <button className="subtleIcon" onClick={() => setDrawerOpen(false)} aria-label="閉じる"><X size={18}/></button>
            </div>
            <button className="drawerNew" onClick={startNewChat}><Plus size={17}/>新しいセッション</button>
            <div className="archiveLabel">RECENT SESSIONS</div>
            {messages.length ? (
              <button className="sessionItem" onClick={() => setDrawerOpen(false)}>
                <MessageSquare size={15}/><span>{messages[0].text}</span>
              </button>
            ) : <p className="archiveEmpty">保存されたセッションはありません。</p>}
            <div className="archiveFoot">現在はローカルプレビューです。会話の保存機能は未接続です。</div>
          </aside>
        </>
      )}

      <main className="originMain">
        <header className="commandBar">
          <div className="breadcrumb">
            <span className="breadcrumbRoot">ORIGIN SPACE</span>
            <span className="breadcrumbSlash">/</span>
            <b>CONVERSATION</b>
          </div>
          <div className="commandRight">
            <div className="previewState"><span className="stateDot"/>CLIENT PREVIEW</div>
            <div className="modelSelect">
              <button className="modelSwitch" onClick={() => setModelMenu(value => !value)} aria-expanded={modelMenu}>
                <span className="modelSwitchIcon"><Orbit size={16}/></span>
                <span className="modelSwitchLabel"><small>SELECTED MODULE</small><b>{model}</b></span>
                <ChevronDown size={14}/>
              </button>
              {modelMenu && (
                <>
                  <button className="popupDismiss" aria-label="閉じる" onClick={() => setModelMenu(false)} />
                  <div className="moduleMenu">
                    <div className="moduleMenuLabel">MODEL MODULES</div>
                    <button className="moduleItem chosenModule" onClick={() => chooseModel('Origin Architect')}>
                      <span className="moduleGlyph"><Command size={17}/></span>
                      <span><b>ORIGIN ARCHITECT</b><small>Programming / Engineering</small></span><i>SELECTED</i>
                    </button>
                    <button className="moduleItem" onClick={() => chooseModel('Origin Oracle')}>
                      <span className="moduleGlyph"><Compass size={17}/></span>
                      <span><b>ORIGIN ORACLE</b><small>Dialogue / Deep Analysis</small></span><i>PREVIEW</i>
                    </button>
                    <div className="moduleMenuFoot">Selectable modules depend on server availability.</div>
                  </div>
                </>
              )}
            </div>
          </div>
        </header>

        <div className="workArea">
          <section className="conversationStage">
            {!messages.length ? (
              <div className="launchScreen">
                <div className="launchIntro">
                  <div className="launchCopy">
                    <div className="eyebrow"><span className="eyebrowLine"/><span>INTELLIGENCE INTERFACE</span><span className="eyebrowIndex">01 — 04</span></div>
                    <h1>思考の、その先へ。</h1>
                    <p>問いを起点に、知識をつなぎ、まだ見えていない答えへ。</p>
                    <div className="launchMeta"><span>ORIGIN CONVERSATION ENGINE</span><span className="metaDot">◆</span><span>VERSION 0.1 / PREVIEW</span></div>
                  </div>
                  <div className="coreVisual" aria-hidden="true">
                    <div className="coreHalo haloA"/><div className="coreHalo haloB"/><div className="coreHalo haloC"/>
                    <div className="coreDisc"><Orbit size={58} strokeWidth={0.8}/></div>
                    <span className="coreSatellite satelliteA"/><span className="coreSatellite satelliteB"/>
                    <span className="coreVisualLabel">ORIGIN / CORE</span>
                  </div>
                </div>

                <div className="moduleStrip">
                  <div className="moduleIdentity">
                    <div className="moduleSymbol"><Command size={20}/></div>
                    <div><small>ACTIVE MODULE</small><b>{model.toUpperCase()}</b><span>Programming · Architecture · Systems</span></div>
                  </div>
                  <div className="moduleStatus"><span className="stateDot"/>SELECTED IN CLIENT</div>
                </div>

                <div className="directionHeader">
                  <div><small>STARTING POINT</small><b>どこから始めますか？</b></div>
                  <span>CHOOSE A DIRECTION <span>↘</span></span>
                </div>
                <div className="directionGrid">
                  {ideas.map(item => (
                    <button className="directionCard" key={item.code} onClick={() => setDraft(item.prompt)}>
                      <div className="directionTop"><span>{item.code} / PROMPT</span><ArrowUpRight size={17}/></div>
                      <b>{item.title}</b>
                      <p>{item.detail}</p>
                    </button>
                  ))}
                </div>
              </div>
            ) : (
              <div className="conversationLog" aria-live="polite">
                <div className="logHeading"><span className="stateDot"/>SESSION IN PROGRESS<span className="logCount">{String(messages.length).padStart(2,'0')} ENTRIES</span></div>
                {messages.map((item, index) => (
                  <article className="logEntry" key={item.id}>
                    <div className="entryIndex">{String(index + 1).padStart(2,'0')}</div>
                    <div className="entryContent">
                      <div className="entryMeta"><b>YOU</b><span>USER INPUT</span></div>
                      <p>{item.text}</p>
                      <button className="copyButton" onClick={() => {
                        navigator.clipboard?.writeText(item.text);
                        setNotice('入力内容をコピーしました。');
                      }} aria-label="入力内容をコピー"><Copy size={14}/>COPY</button>
                    </div>
                  </article>
                ))}
                <div className="pendingResponse"><div className="pendingOrb"><Orbit size={20}/></div><div><b>ORIGIN RESPONSE</b><p>Web版の推論APIはまだ接続されていません。現在は入力UIのプレビューです。</p></div><span>AWAITING CONNECTION</span></div>
              </div>
            )}
          </section>

          <aside className="intelPanel">
            <div className="intelHeading"><span>SESSION CONTROL</span><span>O / 01</span></div>
            <div className="intelCard currentModule">
              <small>01 / CURRENT MODULE</small>
              <div className="intelOrb"><Orbit size={25}/></div>
              <b>{model.toUpperCase()}</b>
              <p>問題を構造化し、設計と実装の道筋を考える専門モジュール。</p>
              <div className="tagRow"><span>LOGIC</span><span>DESIGN</span><span>CODE</span></div>
            </div>
            <div className="intelDivider"/>
            <div className="intelStat"><small>02 / SESSION STATE</small><b>LOCAL PREVIEW</b><span>会話データは保存されません</span></div>
            <div className="intelStat"><small>03 / CONNECTION</small><b className="connectionPending">NOT CONNECTED</b><span>推論APIの接続待ち</span></div>
            <div className="intelFooter"><span>ORIGIN INTERFACE</span><span>BUILT FOR DISCOVERY</span></div>
          </aside>
        </div>

        <footer className="inputDock">
          <div className="inputPanel">
            <div className="inputPanelHead"><span><i className="inputPulse"/>NEW INPUT</span><small>ENTER TO TRANSMIT <b>·</b> SHIFT + ENTER FOR LINE BREAK</small></div>
            <div className="inputPanelBody">
              <textarea
                rows="1"
                placeholder="ORIGINに指示、質問、アイデアを入力..."
                value={draft}
                onChange={event => {
                  setDraft(event.target.value);
                  event.target.style.height = 'auto';
                  event.target.style.height = Math.min(event.target.scrollHeight, 170) + 'px';
                }}
                onKeyDown={event => {
                  if (event.key === 'Enter' && !event.shiftKey) {
                    event.preventDefault();
                    send();
                    event.currentTarget.style.height = 'auto';
                  }
                }}
                aria-label="ORIGINへの入力"
              />
            </div>
            <div className="inputPanelFoot">
              <div className="inputTools">
                <button className="toolButton" aria-label="添付" onClick={() => setNotice('ファイル添付機能は次の開発段階で追加します。')}><Paperclip size={16}/><span>ATTACH</span></button>
                <button className="toolButton" aria-label="音声入力" onClick={() => setNotice('音声入力機能は次の開発段階で追加します。')}><Mic size={16}/><span>VOICE</span></button>
              </div>
              <button className="transmitButton" disabled={!draft.trim()} onClick={() => send()}><span>TRANSMIT</span><ArrowUpRight size={17}/></button>
            </div>
          </div>
          <div className="dockCaption"><span>ORIGIN — AUTONOMOUS INTELLIGENCE PROJECT</span><span>AIの出力は必ず内容を確認してください。</span></div>
        </footer>
      </main>

      {searchOpen && (
        <div className="modalScrim" onClick={() => setSearchOpen(false)}>
          <section className="searchDialog" onClick={event => event.stopPropagation()}>
            <div className="dialogHeader"><div><small>ORIGIN ARCHIVE</small><b>セッション検索</b></div><button className="subtleIcon" onClick={() => setSearchOpen(false)} aria-label="閉じる"><X size={18}/></button></div>
            <div className="searchField"><Search size={17}/><input autoFocus value={searchText} onChange={event => setSearchText(event.target.value)} placeholder="キーワードを入力"/></div>
            <p>履歴の保存・検索は、セッション管理機能の実装時に有効になります。</p>
          </section>
        </div>
      )}

      {notice && <div className="originToast" role="status"><span>{notice}</span><button className="subtleIcon" onClick={() => setNotice('')} aria-label="閉じる"><X size={16}/></button></div>}
    </div>
  );
}