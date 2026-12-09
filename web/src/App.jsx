import { useState } from 'react';
import {
  Menu, ChevronDown, Plus, Mic, ArrowUp, Paperclip, Search,
  Settings, PanelLeftClose, Sparkles, Copy, X
} from 'lucide-react';

const ideas = [
  ['考えを深める', '複雑なテーマを整理して、深く考察する'],
  ['文章をつくる', '伝わりやすく自然な文章を一緒に作成する'],
  ['アイデアを広げる', '新しい視点や可能性を見つける']
];

export default function App() {
  const [menu, setMenu] = useState(false);
  const [modelMenu, setModelMenu] = useState(false);
  const [model, setModel] = useState('Origin Architect');
  const [draft, setDraft] = useState('');
  const [messages, setMessages] = useState([]);
  const [focused, setFocused] = useState(false);
  const [notice, setNotice] = useState('');
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchText, setSearchText] = useState('');

  function send(value = draft) {
    const text = value.trim();
    if (!text) return;
    setMessages(current => [...current, { id: crypto.randomUUID(), text }]);
    setDraft('');
    setFocused(false);
  }

  function startNewChat() {
    setMessages([]);
    setDraft('');
    setMenu(false);
    setSearchOpen(false);
  }

  return (
    <div className="shell">
      <header className="topbar">
        <button className="icon" onClick={() => setMenu(true)} aria-label="メニュー"><Menu /></button>
        <div className="modelwrap">
          <button className="model" onClick={() => setModelMenu(value => !value)} aria-expanded={modelMenu}>
            {model}<ChevronDown size={15}/>
          </button>
          {modelMenu && <div className="popup">
            <button onClick={() => { setModel('Origin Architect'); setModelMenu(false); }}>
              <span>Origin Architect</span>{model === 'Origin Architect' ? ' ✓' : ''}
            </button>
            <button onClick={() => { setModelMenu(false); setNotice('Origin Oracleは現在開発中です。'); }}>
              Origin Oracle <small>準備中</small>
            </button>
          </div>}
        </div>
        <span className="grow"/>
        <button className="icon" onClick={startNewChat} aria-label="新しいチャット"><Plus/></button>
      </header>

      {menu && <div className="scrim" onClick={() => setMenu(false)}>
        <aside className="sidebar" onClick={event => event.stopPropagation()}>
          <div className="sidehead">
            <b className="mark">O</b><b>ORIGIN</b>
            <button className="icon close" onClick={() => setMenu(false)} aria-label="閉じる"><PanelLeftClose/></button>
          </div>
          <button className="sideaction" onClick={startNewChat}><Plus/>新しいチャット</button>
          <button className="sideaction" onClick={() => { setMenu(false); setSearchOpen(true); }}><Search/>チャットを検索</button>
          <small>最近</small>
          {messages.length ? messages.slice(-5).reverse().map(item =>
            <button className="history-item" key={item.id} onClick={() => setMenu(false)}>{item.text}</button>
          ) : <p className="muted">会話履歴はまだありません</p>}
          <div className="bottom"><button className="sideaction" onClick={() => { setMenu(false); setNotice('設定画面は次のUI開発段階で追加します。'); }}><Settings/>設定</button></div>
        </aside>
      </div>}

      <main className="conversation">
        {!messages.length ? (
          <section className="welcome">
            <div className="symbol"><Sparkles/></div>
            <h1>今日は何を考えますか？</h1>
            <p>ORIGINと一緒に、思考を深めましょう。</p>
            <div className="ideas">
              {ideas.map(([title, detail]) => <button key={title} onClick={() => setDraft(detail)}>
                <b>{title}</b><span>{detail}</span>
              </button>)}
            </div>
          </section>
        ) : (
          <section className="messages">
            {messages.map(item => <article className="message" key={item.id}>
              <div className="avatar">U</div>
              <div className="messageBody">
                <b>あなた</b><p>{item.text}</p>
                <button className="copy" onClick={() => { navigator.clipboard?.writeText(item.text); setNotice('メッセージをコピーしました。'); }}>
                  <Copy size={14}/>コピー
                </button>
              </div>
            </article>)}
            <p className="notice">現在は画面プレビューです。AIへの送信機能はまだ接続されていません。</p>
          </section>
        )}
      </main>

      <footer className="composerArea">
        <div className={'composer ' + (focused ? 'focused' : '')}>
          <button className="composerIcon" aria-label="添付" onClick={() => setNotice('ファイル添付機能は後の段階で追加します。')}><Paperclip/></button>
          <textarea
            rows="1"
            placeholder="ORIGINにメッセージを送る"
            value={draft}
            onChange={event => {
              setDraft(event.target.value);
              event.target.style.height = 'auto';
              event.target.style.height = Math.min(event.target.scrollHeight, 150) + 'px';
            }}
            onFocus={() => setFocused(true)}
            onBlur={() => setFocused(false)}
            onKeyDown={event => {
              if (event.key === 'Enter' && !event.shiftKey) {
                event.preventDefault();
                send();
                event.currentTarget.style.height = 'auto';
              }
            }}
          />
          <button className="composerIcon" aria-label="音声入力" onClick={() => setNotice('音声入力機能は後の段階で追加します。')}><Mic/></button>
          <button className="send" disabled={!draft.trim()} onClick={() => send()} aria-label="送信"><ArrowUp/></button>
        </div>
        <small>ORIGINは誤った情報を生成する場合があります。重要な内容は確認してください。</small>
      </footer>

      {searchOpen && <div className="modalScrim" onClick={() => setSearchOpen(false)}>
        <section className="searchDialog" onClick={event => event.stopPropagation()}>
          <div className="dialogHeader"><b>チャットを検索</b><button className="icon" onClick={() => setSearchOpen(false)} aria-label="閉じる"><X/></button></div>
          <div className="searchField"><Search size={18}/><input autoFocus value={searchText} onChange={event => setSearchText(event.target.value)} placeholder="キーワードを入力"/></div>
          <p>このプレビューでは会話履歴を保存していません。検索・履歴保存は後の段階で実装します。</p>
        </section>
      </div>}

      {notice && <div className="modalScrim" onClick={() => setNotice('')}>
        <section className="noticeDialog" onClick={event => event.stopPropagation()}>
          <p>{notice}</p><button onClick={() => setNotice('')}>OK</button>
        </section>
      </div>}
    </div>
  );
}