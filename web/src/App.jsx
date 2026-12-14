import { useState } from 'react';
import {
  Menu, ChevronDown, Plus, Mic, ArrowUp, Paperclip, Search,
  Settings, PanelLeftClose, Sparkles, Copy, X, SquarePen,
  MessageSquare, SlidersHorizontal
} from 'lucide-react';

const ideas = [
  ['考えを深める', '複雑なテーマを整理して、深く考察する'],
  ['文章をつくる', '伝わりやすく自然な文章を一緒に作成する'],
  ['アイデアを広げる', '新しい視点や可能性を見つける']
];

const newId = () => globalThis.crypto?.randomUUID?.() ?? String(Date.now() + Math.random());

export default function App() {
  const [menu, setMenu] = useState(false);
  const [collapsed, setCollapsed] = useState(false);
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
    setMenu(false);
    setSearchOpen(false);
    setModelMenu(false);
  }

  function chooseModel(nextModel) {
    if (nextModel === 'Origin Oracle') {
      setModelMenu(false);
      setNotice('Origin Oracleは、サーバー側のモデル設定が完了してから利用できます。');
      return;
    }
    setModel(nextModel);
    setModelMenu(false);
  }

  function openSearch() {
    setMenu(false);
    setSearchOpen(true);
  }

  return (
    <div className={'shell' + (collapsed ? ' sidebarCollapsed' : '')}>
      <aside className={'sidebar' + (menu ? ' sidebarOpen' : '')}>
        <div className="sideTop">
          <div className="brand">
            <span className="brandMark">O</span>
            <span className="brandName">ORIGIN</span>
            <span className="brandSub">CHAT</span>
          </div>
          <button className="icon collapseButton" onClick={() => setCollapsed(value => !value)} aria-label="サイドバーを折りたたむ">
            <PanelLeftClose size={19} />
          </button>
          <button className="icon mobileClose" onClick={() => setMenu(false)} aria-label="閉じる">
            <X size={19} />
          </button>
        </div>

        <nav className="sideNav" aria-label="メインメニュー">
          <button className="navButton primaryNav" onClick={startNewChat}>
            <SquarePen size={18} /><span>新しいチャット</span>
          </button>
          <button className="navButton" onClick={openSearch}>
            <Search size={18} /><span>チャットを検索</span>
          </button>
          <button className="navButton" onClick={() => setNotice('GPT・モデル管理はモデル接続段階で追加します。')}>
            <SlidersHorizontal size={18} /><span>モデル一覧</span>
          </button>
        </nav>

        <div className="historySection">
          <div className="sectionLabel">最近のチャット</div>
          {messages.length ? (
            <button className="historyItem activeHistory" onClick={() => setMenu(false)}>
              <MessageSquare size={15} />
              <span>{messages[0].text}</span>
            </button>
          ) : (
            <p className="emptyHistory">会話はここに表示されます</p>
          )}
        </div>

        <div className="sidebarBottom">
          <button className="navButton" onClick={() => setNotice('設定画面は次の開発段階で追加します。')}>
            <Settings size={18} /><span>設定</span>
          </button>
          <div className="profile">
            <div className="profileAvatar">O</div>
            <div className="profileText"><b>ORIGIN</b><small>ローカルプレビュー</small></div>
          </div>
        </div>
      </aside>

      {menu && <button className="mobileScrim" onClick={() => setMenu(false)} aria-label="メニューを閉じる" />}

      <div className="mainPanel">
        <header className="topbar">
          <button className="icon desktopMenu" onClick={() => setCollapsed(value => !value)} aria-label="サイドバー">
            <PanelLeftClose size={19} />
          </button>
          <button className="icon mobileMenu" onClick={() => setMenu(true)} aria-label="メニュー">
            <Menu size={20} />
          </button>

          <div className="modelWrap">
            <button className="modelButton" onClick={() => setModelMenu(value => !value)} aria-expanded={modelMenu}>
              <span>{model}</span><ChevronDown size={15} />
            </button>
            {modelMenu && (
              <>
                <button className="popupDismiss" aria-label="閉じる" onClick={() => setModelMenu(false)} />
                <div className="modelPopup">
                  <div className="popupLabel">モデルを選択</div>
                  <button className="modelOption selectedModel" onClick={() => chooseModel('Origin Architect')}>
                    <span className="modelGlyph"><Sparkles size={16} /></span>
                    <span className="modelOptionText"><b>Origin Architect</b><small>プログラミング・設計</small></span>
                    <span className="modelCheck">✓</span>
                  </button>
                  <button className="modelOption" onClick={() => chooseModel('Origin Oracle')}>
                    <span className="modelGlyph"><Sparkles size={16} /></span>
                    <span className="modelOptionText"><b>Origin Oracle</b><small>会話・分析（準備中）</small></span>
                  </button>
                  <div className="popupFoot">利用可能なモデルはサーバー設定に応じて変わります。</div>
                </div>
              </>
            )}
          </div>

          <div className="topbarSpacer" />
          <button className="icon topNewChat" onClick={startNewChat} aria-label="新しいチャット">
            <SquarePen size={19} />
          </button>
        </header>

        <div className="chatWorkspace">
          <main className="conversation">
            {!messages.length ? (
              <section className="welcome">
                <div className="welcomeMark"><Sparkles size={25} /></div>
                <h1>今日は何をお手伝いしましょうか？</h1>
                <p>ORIGINと一緒に、考えを整理し、新しい可能性を見つけましょう。</p>
                <div className="ideas">
                  {ideas.map(([title, detail], index) => (
                    <button className="ideaCard" key={title} onClick={() => setDraft(detail)}>
                      <span className="ideaIcon">{index === 0 ? '✦' : index === 1 ? '✎' : '✧'}</span>
                      <b>{title}</b>
                      <span className="ideaDetail">{detail}</span>
                    </button>
                  ))}
                </div>
              </section>
            ) : (
              <section className="messages" aria-live="polite">
                {messages.map(item => (
                  <article className="message" key={item.id}>
                    <div className="userBubble"><p>{item.text}</p></div>
                    <button className="copyButton" onClick={() => {
                      navigator.clipboard?.writeText(item.text);
                      setNotice('メッセージをコピーしました。');
                    }} aria-label="メッセージをコピー">
                      <Copy size={14} />
                    </button>
                  </article>
                ))}
                <div className="previewNotice">
                  <Sparkles size={15} />
                  <span>Web版は現在プレビューです。AI応答APIとの接続はこれから行います。</span>
                </div>
              </section>
            )}
          </main>

          <footer className="composerArea">
            <div className="composer">
              <button className="composerIcon attachButton" aria-label="添付" onClick={() => setNotice('ファイル添付機能は次の開発段階で追加します。')}>
                <Plus size={21} />
              </button>
              <textarea
                rows="1"
                placeholder="メッセージを入力"
                value={draft}
                onChange={event => {
                  setDraft(event.target.value);
                  event.target.style.height = 'auto';
                  event.target.style.height = Math.min(event.target.scrollHeight, 180) + 'px';
                }}
                onKeyDown={event => {
                  if (event.key === 'Enter' && !event.shiftKey) {
                    event.preventDefault();
                    send();
                    event.currentTarget.style.height = 'auto';
                  }
                }}
                aria-label="メッセージ"
              />
              <button className="composerIcon micButton" aria-label="音声入力" onClick={() => setNotice('音声入力機能は次の開発段階で追加します。')}>
                <Mic size={19} />
              </button>
              <button className="sendButton" disabled={!draft.trim()} onClick={() => send()} aria-label="送信">
                <ArrowUp size={19} />
              </button>
            </div>
            <small className="disclaimer">ORIGINは誤った情報を生成する場合があります。重要な内容は確認してください。</small>
          </footer>
        </div>
      </div>

      {searchOpen && (
        <div className="modalScrim" onClick={() => setSearchOpen(false)}>
          <section className="searchDialog" onClick={event => event.stopPropagation()}>
            <div className="dialogHeader">
              <b>チャットを検索</b>
              <button className="icon" onClick={() => setSearchOpen(false)} aria-label="閉じる"><X size={18} /></button>
            </div>
            <div className="searchField">
              <Search size={18} />
              <input autoFocus value={searchText} onChange={event => setSearchText(event.target.value)} placeholder="キーワードを入力" />
            </div>
            <p>会話履歴の保存・検索機能は、履歴管理の実装時に有効になります。</p>
          </section>
        </div>
      )}

      {notice && (
        <div className="toast" role="status">
          <span>{notice}</span>
          <button className="icon" onClick={() => setNotice('')} aria-label="閉じる"><X size={16} /></button>
        </div>
      )}
    </div>
  );
}