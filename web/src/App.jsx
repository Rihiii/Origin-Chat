import { useEffect, useState } from 'react';
import {
  Menu, ChevronDown, Plus, Mic, ArrowUp, Paperclip, Search,
  Settings, PanelLeftClose, Sparkles, Copy, X, LoaderCircle
} from 'lucide-react';

const ideas = [
  ['考えを深める', '複雑なテーマを整理して、深く考察する'],
  ['文章をつくる', '伝わりやすく自然な文章を一緒に作成する'],
  ['アイデアを広げる', '新しい視点や可能性を見つける']
];

const modelLabels = {
  'origin-architect': 'Origin Architect',
  'origin-oracle': 'Origin Oracle'
};

export default function App() {
  const [menu, setMenu] = useState(false);
  const [modelMenu, setModelMenu] = useState(false);
  const [model, setModel] = useState('origin-architect');
  const [draft, setDraft] = useState('');
  const [messages, setMessages] = useState([]);
  const [focused, setFocused] = useState(false);
  const [notice, setNotice] = useState('');
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchText, setSearchText] = useState('');
  const [settingsOpen, setSettingsOpen] = useState(false);
  const [apiBaseURL, setApiBaseURL] = useState(() => sessionStorage.getItem('origin.api.baseURL') || '');
  const [apiKey, setApiKey] = useState(() => sessionStorage.getItem('origin.api.key') || '');
  const [supabasePublishableKey, setSupabasePublishableKey] = useState(() => sessionStorage.getItem('origin.api.publishableKey') || '');
  const [editingBaseURL, setEditingBaseURL] = useState('');
  const [editingApiKey, setEditingApiKey] = useState('');
  const [editingPublishableKey, setEditingPublishableKey] = useState('');
  const [availableModels, setAvailableModels] = useState([]);
  const [connectionStatus, setConnectionStatus] = useState('未接続');
  const [isSending, setIsSending] = useState(false);

  useEffect(() => {
    let cancelled = false;
    async function loadModels() {
      if (!apiBaseURL || !apiKey || !supabasePublishableKey) {
        setAvailableModels([]);
        setConnectionStatus('未接続');
        return;
      }
      setConnectionStatus('接続確認中');
      try {
        const response = await fetch(apiBaseURL.replace(/\/+$/, '') + '/v1/models', {
          headers: {
            Authorization: `Bearer ${apiKey}`,
            apikey: supabasePublishableKey
          }
        });
        const payload = await response.json().catch(() => ({}));
        if (!response.ok) throw new Error(payload.message || payload.detail || payload.error || `HTTP ${response.status}`);
        if (cancelled) return;
        const ids = (payload.data || []).map(item => item.id).filter(id => modelLabels[id]);
        setAvailableModels(ids);
        setConnectionStatus(ids.length ? '接続済み' : 'API接続済み・モデル未設定');
        if (ids.length && !ids.includes(model)) setModel(ids[0]);
      } catch (error) {
        if (cancelled) return;
        setAvailableModels([]);
        setConnectionStatus('接続エラー');
      }
    }
    loadModels();
    return () => { cancelled = true; };
  }, [apiBaseURL, apiKey]);

  function openSettings() {
    setMenu(false);
    setEditingBaseURL(apiBaseURL);
    setEditingApiKey(apiKey);
    setEditingPublishableKey(supabasePublishableKey);
    setSettingsOpen(true);
  }

  function saveSettings(event) {
    event.preventDefault();
    const normalized = editingBaseURL.trim().replace(/\/+$/, '');
    try {
      const parsed = new URL(normalized);
      if (!['http:', 'https:'].includes(parsed.protocol)) throw new Error('invalid protocol');
      if (parsed.protocol !== 'https:' && !['localhost', '127.0.0.1'].includes(parsed.hostname)) {
        throw new Error('https required');
      }
    } catch {
      setNotice('API URLを確認してください。本番環境ではHTTPSが必要です。');
      return;
    }
    const cleanKey = editingApiKey.trim();
    sessionStorage.setItem('origin.api.baseURL', normalized);
    const cleanPublishableKey = editingPublishableKey.trim();
    if (!cleanPublishableKey.startsWith('sb_publishable_')) {
      setNotice('Supabase Publishable Key（sb_publishable_...）を入力してください。');
      return;
    }
    sessionStorage.setItem('origin.api.key', cleanKey);
    sessionStorage.setItem('origin.api.publishableKey', cleanPublishableKey);
    setApiBaseURL(normalized);
    setApiKey(cleanKey);
    setSupabasePublishableKey(cleanPublishableKey);
    setSettingsOpen(false);
  }

  function clearSettings() {
    sessionStorage.removeItem('origin.api.baseURL');
    sessionStorage.removeItem('origin.api.key');
    sessionStorage.removeItem('origin.api.publishableKey');
    setApiBaseURL('');
    setApiKey('');
    setSupabasePublishableKey('');
    setEditingBaseURL('');
    setEditingApiKey('');
    setAvailableModels([]);
    setConnectionStatus('未接続');
  }

  async function send(value = draft) {
    const text = value.trim();
    if (!text || isSending) return;
    if (!apiBaseURL || !apiKey) {
      setSettingsOpen(true);
      setNotice('先にAPI接続設定で、ORIGIN APIのURLとクライアント用APIキーを設定してください。');
      return;
    }
    if (!availableModels.includes(model)) {
      setNotice('選択したモデルはAPIサーバーで利用できません。モデル設定とチェックポイントを確認してください。');
      return;
    }

    const nextMessages = [...messages, { id: crypto.randomUUID(), role: 'user', text }];
    setMessages(nextMessages);
    setDraft('');
    setFocused(false);
    setIsSending(true);
    try {
      const response = await fetch(apiBaseURL.replace(/\/+$/, '') + '/v1/chat/completions', {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${apiKey}`,
          apikey: supabasePublishableKey,
          'Content-Type': 'application/json'
        },
        body: JSON.stringify({
          model,
          messages: nextMessages.map(item => ({ role: item.role, content: item.text })),
          max_tokens: 256,
          temperature: 0.7,
          stream: false
        })
      });
      const payload = await response.json().catch(() => ({}));
      if (!response.ok) throw new Error(payload.message || payload.detail || payload.error || `ORIGIN API error: HTTP ${response.status}`);
      const answer = payload.choices?.[0]?.message?.content;
      if (typeof answer !== 'string' || !answer.trim()) throw new Error('ORIGINから空の応答が返されました。');
      setMessages(current => [...current, {
        id: crypto.randomUUID(),
        role: 'assistant',
        text: answer
      }]);
    } catch (error) {
      setNotice(error.message || 'ORIGIN APIに接続できませんでした。');
    } finally {
      setIsSending(false);
    }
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
            {modelLabels[model] || 'Origin'}<ChevronDown size={15}/>
          </button>
          {modelMenu && <div className="popup">
            {availableModels.map(id => (
              <button key={id} onClick={() => { setModel(id); setModelMenu(false); }}>
                <span>{modelLabels[id]}</span>{model === id ? ' ✓' : ''}
              </button>
            ))}
            {!availableModels.length && <button disabled><span>利用可能なモデルなし</span></button>}
          </div>}
        </div>
        <span className="connection-status">{connectionStatus}</span>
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
          {messages.length ? messages.filter(item => item.role === 'user').slice(-5).reverse().map(item =>
            <button className="history-item" key={item.id} onClick={() => setMenu(false)}>{item.text}</button>
          ) : <p className="muted">会話履歴はまだありません</p>}
          <div className="bottom"><button className="sideaction" onClick={openSettings}><Settings/>API接続設定</button></div>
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
              <div className={'avatar ' + (item.role === 'assistant' ? 'assistantAvatar' : '')}>{item.role === 'assistant' ? 'O' : 'U'}</div>
              <div className="messageBody">
                <b>{item.role === 'assistant' ? modelLabels[model] || 'ORIGIN' : 'あなた'}</b><p>{item.text}</p>
                <button className="copy" onClick={() => { navigator.clipboard?.writeText(item.text); setNotice('メッセージをコピーしました。'); }}>
                  <Copy size={14}/>コピー
                </button>
              </div>
            </article>)}
            {isSending && <div className="sending"><LoaderCircle size={16} className="spin"/> ORIGINが考えています…</div>}
          </section>
        )}
      </main>

      <footer className="composerArea">
        <div className={'composer ' + (focused ? 'focused' : '')}>
          <button className="composerIcon" aria-label="添付" onClick={() => setNotice('ファイル添付機能は次の段階で追加します。')}><Paperclip/></button>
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
          <button className="composerIcon" aria-label="音声入力" onClick={() => setNotice('音声入力機能は次の段階で追加します。')}><Mic/></button>
          <button className="send" disabled={!draft.trim() || isSending} onClick={() => send()} aria-label="送信">
            {isSending ? <LoaderCircle size={17} className="spin"/> : <ArrowUp/>}
          </button>
        </div>
        <small>ORIGINは誤った情報を生成する場合があります。重要な内容は確認してください。</small>
      </footer>

      {searchOpen && <div className="modalScrim" onClick={() => setSearchOpen(false)}>
        <section className="searchDialog" onClick={event => event.stopPropagation()}>
          <div className="dialogHeader"><b>チャットを検索</b><button className="icon" onClick={() => setSearchOpen(false)} aria-label="閉じる"><X/></button></div>
          <div className="searchField"><Search size={18}/><input autoFocus value={searchText} onChange={event => setSearchText(event.target.value)} placeholder="キーワードを入力"/></div>
          <p>会話履歴のクラウド保存・検索は次の段階で追加します。</p>
        </section>
      </div>}

      {settingsOpen && <div className="modalScrim" onClick={() => setSettingsOpen(false)}>
        <form className="settingsDialog" onSubmit={saveSettings} onClick={event => event.stopPropagation()}>
          <div className="dialogHeader"><b>ORIGIN API接続設定</b><button type="button" className="icon" onClick={() => setSettingsOpen(false)} aria-label="閉じる"><X/></button></div>
          <label>API Base URL
            <input value={editingBaseURL} onChange={event => setEditingBaseURL(event.target.value)} placeholder="https://your-origin-api.example.com" autoComplete="url"/>
          </label>
          <label>クライアント用APIキー
            <input type="password" value={editingApiKey} onChange={event => setEditingApiKey(event.target.value)} placeholder="org_live_..." autoComplete="off"/>
          </label>
          <label>Supabase Publishable Key
            <input type="password" value={editingPublishableKey} onChange={event => setEditingPublishableKey(event.target.value)} placeholder="sb_publishable_..." autoComplete="off"/>
          </label>
          <p>クライアント用APIキーとPublishable Keyはこのブラウザーのタブセッション内だけに保存します。管理者キーやSupabase Secret Keyは絶対に入力しないでください。本番環境ではHTTPSを使用してください。</p>
          <div className="settingsActions">
            <button type="button" className="secondaryAction" onClick={clearSettings}>接続情報を消去</button>
            <button type="submit" className="primaryAction">保存して接続</button>
          </div>
        </form>
      </div>}

      {notice && <div className="modalScrim" onClick={() => setNotice('')}>
        <section className="noticeDialog" onClick={event => event.stopPropagation()}>
          <p>{notice}</p><button onClick={() => setNotice('')}>OK</button>
        </section>
      </div>}
    </div>
  );
}
