# PlugMap

ケーブルとデバイスの接続をマップで管理する Flutter アプリです。

- **未ログイン**: データは端末内 JSON のみ
- **ログイン時**: 編集のたびに Supabase へ自動同期（last-write-wins）

## セットアップ

```bash
flutter pub get
```

### ローカルのみで起動

dart-define なしでも起動できます（クラウド同期・ログインは無効）。

```bash
flutter run
```

### Supabase 同期を有効にする

1. [Supabase](https://supabase.com/) でプロジェクトを作成する
2. SQL Editor で `supabase/migrations/` 配下を番号順に実行する  
   （`001`〜`008`。正規化後は `profiles` / `devices` / `cables` / `connections`。`006`/`007` はアカウント自己削除 RPC、`008` はケーブル並び順・線色）
3. Authentication → Providers でログイン方法を有効にする  
   - **Email**: 開発中は Confirm email をオフにするとすぐログインできます  
   - **Google** / **Apple**: 下の「ソーシャルログイン」を参照
4. Authentication → URL Configuration を設定する  
   - **Site URL**: `https://nokorikastudio.com/auth/confirmed/`  
   - **Redirect URLs** に次を追加  
     - `com.nokorikastudio.plugmap://login-callback`（OAuth / パスワード再設定用）  
     - `https://nokorikastudio.com/auth/confirmed/`（メール確認）  
     - 念のため末尾スラッシュなしも可  
5. **Project URL** を控える（重要）  
   - OK: `https://xxxx.supabase.co`（末尾に何も付けない）  
   - NG: `https://xxxx.supabase.co/rest/v1`（Data API の REST エンドポイント）  
   - Connect ボタン、または Settings → Data API の **Project URL** を使う  
6. API Keys でキーを控える（どちらか一方で可）  
   - **Publishable key**（`sb_publishable_...`）  
   - または **Legacy anon key**（`eyJ...`）  
   - **Secret key は使わない**
7. [`supabase.env.example`](supabase.env.example) をコピーして `supabase.env` を作り、URL とキーを入れる  
   （`supabase.env` は gitignore 済み）  
   PC で確認メールを開く場合は `AUTH_EMAIL_REDIRECT_URL` も入れる  
8. 次のように起動／ビルドする（**ホットリスタートではなくフル再起動**）

```bash
# 開発
flutter run --dart-define-from-file=supabase.env

# Android ストア用
flutter build appbundle --dart-define-from-file=supabase.env

# iOS ストア用
flutter build ipa --dart-define-from-file=supabase.env
```

キーはリポジトリにコミットしないでください。

### メール確認（PC のブラウザで開いて閉じる）

本番の完了ページは次を使います。

- https://nokorikastudio.com/auth/confirmed/

1. Supabase の **Site URL** と **Redirect URLs** に上記 URL を入れる  
2. `supabase.env` に書く（未設定でもアプリ側のデフォルトは同じ URL）  

```json
"AUTH_EMAIL_REDIRECT_URL": "https://nokorikastudio.com/auth/confirmed/"
```

3. アプリをフル再起動してから新規登録し直す  

ローカル検証用の静的 HTML ひな形は [`hosting/auth-complete.html`](hosting/auth-complete.html) にあります。

### パスワード再設定（アプリ内）

再設定リンクはアプリのディープリンク  
`com.nokorikastudio.plugmap://login-callback` に戻します。

1. Supabase の **Redirect URLs** に上記ディープリンクがあることを確認  
2. アプリのログイン画面 → **パスワードを忘れた** → メール送信  
3. **スマホのメールアプリ**でリンクを開く（アプリが起動する）  
4. アプリ内で新しいパスワードを設定  

PC のブラウザだけで完結させたい場合の任意ひな形は  
[`hosting/auth-reset.html`](hosting/auth-reset.html) にあります。

既存メールで新規登録した場合は、ログイン画面へ切り替えつつ案内を表示します。

### ソーシャルログイン（Google / Apple）

アプリ側はメールに加えて **Google** と **Apple** のボタンを表示します。使うには Supabase 側のプロバイダ設定が必要です。

#### 共通

1. Authentication → URL Configuration → **Redirect URLs** に  
   `com.nokorikastudio.plugmap://login-callback` を追加
2. ログイン後はブラウザからこの URL でアプリに戻ります（Android / iOS のディープリンク済み）

#### Google

1. [Google Cloud Console](https://console.cloud.google.com/) で OAuth クライアント（Web）を作成
2. 承認済みリダイレクト URI に  
   `https://<project-ref>.supabase.co/auth/v1/callback` を追加
3. Supabase → Authentication → Providers → **Google** をオンにし、Client ID / Secret を貼る  
   詳細: [Sign in with Google](https://supabase.com/docs/guides/auth/social-sign-in/auth-google)

#### Apple

1. Apple Developer で App ID（`com.nokorikastudio.plugmap`）に **Sign in with Apple** を有効化する  
   （Xcode の Signing & Capabilities にも同じ Capability があること）
2. ブラウザ経由 OAuth（Android 等）用に Services ID とキーも用意する
3. Supabase → Authentication → Providers → **Apple** をオンにし設定する  
   - **Client IDs**: 先頭に Services ID、続けて Bundle ID `com.nokorikastudio.plugmap` を追加  
     （iOS ネイティブは Bundle ID、Web/OAuth は先頭の Services ID を使う）
   - Secret など: [Sign in with Apple](https://supabase.com/docs/guides/auth/social-sign-in/auth-apple)
4. iOS ではアプリが **ネイティブ Sign in with Apple** を使い、Android 等は OAuth を使います
5. App Store 公開で他のソーシャルログインを出すなら **Sign in with Apple** も必須です

### ログインできないとき

1. **`Invalid path specified in request URL`**  
   → URL に `/rest/v1` などが付いています。`https://xxxx.supabase.co` だけにしてフル再起動  
2. Authentication → Providers → Email がオンか  
3. 開発中は **Confirm email をオフ**  
4. 確認メールを開くと `localhost:3000` になる / 真っ黒なタブ / `otp_expired`  
   → 「メール確認」の HTTPS 完了ページを置き、Site URL / Redirect URLs /  
     `AUTH_EMAIL_REDIRECT_URL` を合わせてから **新しい確認メール**で再試行  
     （古いメールのリンクは使えません）  
5. SQL migration（`001`〜`004`）を実行済みか  
6. **`permission denied for table ...`**  
   → SQL Editor で該当 migration（特に `002` の GRANT と `003`）を再実行  
7. Secret キーを渡していないか

## 使い方（同期）

1. ホーム右上のアカウントアイコンを開く
2. Google / Apple、またはメール／パスワードで新規登録またはログイン
3. 以降の追加・接続・削除は端末保存後に自動でクラウドへ upsert
4. ログアウトしても端末内データは残ります（クラウド側も削除しません）

## テスト

```bash
flutter test
```
