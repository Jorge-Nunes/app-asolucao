# A Solução — repositório de build (Android + iOS via Codemagic)

Este repositório contém **somente o necessário para compilar o app A Solução**
(`com.asolucao.rastreamento`, versão `1.2.0+3`), com configuração pronta para o
[Codemagic](https://codemagic.io).

## O que já está pronto aqui

- Código Flutter (`lib/`), testes (`test/`) e assets usados pelo `pubspec.yaml`
- Projeto Android com assinatura de release compatível com **Codemagic**
  (`CM_KEYSTORE_PATH`, `CM_KEYSTORE_PASSWORD`, `CM_KEY_ALIAS`, `CM_KEY_PASSWORD`)
- Projeto iOS ajustado para a marca:
  - Bundle ID `com.asolucao.rastreamento` (Runner e RunnerTests)
  - Nome exibido **A Solução**, ícones novos, LaunchScreen escuro, Face ID em PT-BR
  - `DEVELOPMENT_TEAM` antigo do Traccar removido (o Codemagic define o time pela conta Apple)
  - `aps-environment = production` em `Runner.entitlements` (build de App Store)
- `codemagic.yaml` com os workflows ativos:
  - `android-release` → gera **AAB assinado** + **APK universal assinado**
  - `ios-build-check` → compila iOS release **sem assinatura** (só valida o código, não gera IPA para loja)
  - `ios-release` (assinado, para App Store/TestFlight) fica **comentado** no fim do arquivo até você ter conta no Apple Developer Program
- `.gitignore` bloqueando keystores, `key.properties`, `.p12`, `.p8`, builds etc.

> **Importante:** mantenha o repositório remoto como **privado**. Ele contém
> `google-services.json` e a chave de Maps do Android (chaves de cliente), além de
> configurações do app. **Nunca** faça commit do keystore, senhas ou chaves Apple.

---

## Passo 1 — Criar o repositório remoto e enviar o código

O repositório local já está inicializado e com o commit inicial na branch `main`
em `/home/jorge/Projetos/app_asolucao/asolucao-app`.

1. Crie um repositório **vazio e privado** no GitHub (ou GitLab/Bitbucket), por
   exemplo com o nome `asolucao-app`. Não marque para criar README/.gitignore.
2. Copie a URL SSH ou HTTPS do repositório e rode:

```bash
cd /home/jorge/Projetos/app_asolucao/asolucao-app
git remote add origin git@github.com:SEU_USUARIO/asolucao-app.git
# ou: git remote add origin https://github.com/SEU_USUARIO/asolucao-app.git
git push -u origin main
```

Se ainda não tiver chave SSH cadastrada no GitHub, use a URL HTTPS (vai pedir
usuário e token) ou cadastre a chave pública `~/.ssh/id_ed25519.pub` no GitHub.

---

## Passo 2 — Conectar o repositório ao Codemagic

1. Entre em <https://codemagic.io> com a conta que você já possui.
2. **Add application** → escolha o provedor (GitHub/GitLab/Bitbucket) → autorize o
   acesso ao repositório `asolucao-app`.
3. Selecione o projeto e o tipo **Flutter** (com `codemagic.yaml`). O Codemagic lê
   o arquivo `codemagic.yaml` do repositório e mostra os workflows
   `android-release` e `ios-build-check`.
4. Para começar, rode apenas o **android-release**.

---

## Passo 3 — Assinatura Android (uma vez só)

O workflow `android-release` referencia o keystore com o nome
**`asolucao_release`** (`android_signing: - asolucao_release` no `codemagic.yaml`).

No Codemagic: **Team settings → Code signing identities → Android keystore → Add keystore**
(precisa ser admin do time) e preencha:

| Campo | Valor |
|---|---|
| Reference name | `asolucao_release` |
| Keystore file | `/home/jorge/Projetos/app_asolucao/environment/asolucao-release.jks` |
| Keystore password | valor de `storePassword` em `/home/jorge/Projetos/app_asolucao/environment/key.properties` |
| Key alias | `asolucao` |
| Key password | valor de `keyPassword` em `/home/jorge/Projetos/app_asolucao/environment/key.properties` |

Para ver os valores localmente (não compartilhe nem commite):

```bash
cat /home/jorge/Projetos/app_asolucao/environment/key.properties
```

O Codemagic injeta automaticamente `CM_KEYSTORE_PATH`, `CM_KEYSTORE_PASSWORD`,
`CM_KEY_ALIAS` e `CM_KEY_PASSWORD`; o `android/app/build.gradle.kts` já lê essas
variáveis e assina o release com esse keystore.

> Se o Codemagic não aceitar o nome de referência com underscore, use outro nome
> e ajuste a linha `- asolucao_release` no `codemagic.yaml` para o nome escolhido.

## Passo 4 — Rodar o build Android

1. Na tela do app no Codemagic, clique em **Start new build** → workflow
   **Android Release (AAB + APK)**.
2. O workflow executa: `flutter pub get` → `flutter analyze` → `flutter test` →
   `flutter build appbundle --release` → `flutter build apk --release`.
3. Ao terminar, baixe em **Artifacts**:
   - `app-release.aab` (para subir na Google Play Console)
   - `app-release.apk` (instalar direto em celular Android)
   - `mapping.txt` (símbolos para analisar crashes)
4. Confira no log que a assinatura foi feita com o keystore e que os 71 testes
   passaram.

> O workflow Android está em `instance_type: mac_mini_m2` porque máquinas Linux
> (`linux_x2`) exigem conta com billing habilitado no Codemagic. Se o seu plano
> permitir Linux, troque `instance_type` do `android-release` para `linux_x2` e
> economize minutos de macOS. Fique de olho na cota mensal da conta gratuita.

---

## Passo 5 — iOS (opcional agora; necessário para publicar na App Store)

**Sem conta paga no Apple Developer Program não é possível gerar IPA assinado
para App Store/TestFlight.** Por isso o workflow assinado `ios-release` está
comentado no fim do `codemagic.yaml`.

O que já dá para fazer sem a conta Apple:
- usar o workflow **`ios-build-check`** para compilar o projeto iOS em release
  sem assinatura (`flutter build ios --release --no-codesign`) e detectar
  erros de código/dependências. Ele gera `Runner-unsigned.zip` em Artifacts,
  que serve apenas para validação (não instala em iPhone nem vai para loja).

Quando adquirir a conta paga (**Apple Developer Program**, US$ 99/ano, e
execução em máquina macOS do Codemagic — já configurada no workflow), siga os
passos abaixo e depois **descomente o bloco `ios-release`** no final do
`codemagic.yaml` antes de rodá-lo.

### 5.1 Apple Developer / App Store Connect

1. Em <https://developer.apple.com> → **Certificates, Identifiers & Profiles** →
   **Identifiers** → crie um **App ID explícito** `com.asolucao.rastreamento`
   e habilite a capability **Push Notifications** (é necessária porque
   `Runner.entitlements` usa `aps-environment`).
2. Em <https://appstoreconnect.apple.com> → **Apps** → crie o app:
   - Plataforma: iOS
   - Nome: **A Solução**
   - Idioma principal: Português (Brasil)
   - Bundle ID: `com.asolucao.rastreamento`
   - SKU: `asolucao-ios`
3. Em **Users and Access → Integrations → App Store Connect API** crie uma chave
   com acesso **App Manager**, baixe o arquivo `.p8` e anote **Issuer ID** e
   **Key ID** (o `.p8` só pode ser baixado uma vez).

### 5.2 Configurar no Codemagic

1. **Team settings → Integrations → Developer Portal (App Store Connect)** →
   adicione a chave com o nome **`asolucao_appstore`** (precisa ser exatamente
   esse nome, ou ajuste `integrations.app_store_connect` no `codemagic.yaml`),
   informando Issuer ID, Key ID e o arquivo `.p8`.
2. **Team settings → Environment variables** → crie o grupo **`ios_signing`** e
   adicione a variável **secreta** `CERTIFICATE_PRIVATE_KEY`.
   - Já foi gerada uma chave RSA dedicada em
     `/home/jorge/Projetos/app_asolucao/environment/ios_distribution_private_key`.
   - Copie **todo o conteúdo** do arquivo (incluindo `-----BEGIN RSA PRIVATE KEY-----`
     e `-----END RSA PRIVATE KEY-----`) para o valor da variável:
     ```bash
     cat /home/jorge/Projetos/app_asolucao/environment/ios_distribution_private_key
     ```
   - Marque **Secret**. O Codemagic usará essa chave para criar/obter o
     certificado Apple Distribution e o perfil App Store automaticamente.
3. Descomente o workflow `ios-release` no final do `codemagic.yaml`, faça
   commit/push e rode **iOS Release (IPA para App Store/TestFlight)**. O script:
   inicializa o keychain, executa `app-store-connect fetch-signing-files` com
   `--type IOS_APP_STORE --create`, instala o certificado, aplica o perfil no
   projeto (`xcode-project use-profiles`) e gera o IPA assinado em
   `build/ios/ipa/*.ipa` (artifact do build).
4. **TestFlight automático (opcional):** copie o Apple ID numérico do app em
   App Store Connect → App Information → Apple ID, adicione a variável
   `APP_STORE_APPLE_ID` no Codemagic e descomente o bloco `publishing:` do
   `ios-release` no `codemagic.yaml`. Sem isso, baixe o IPA em Artifacts e envie
   pelo app **Transporter** (não precisa de Mac).

### 5.3 Pendência importante de push no iOS

O `ios/Runner/GoogleService-Info.plist` atual é do app iOS antigo do Traccar
(`org.traccar.TraccarManager`). O build iOS compila, mas **notificações push no
iOS só funcionarão depois que:**

1. você cadastrar no Firebase um app iOS com bundle `com.asolucao.rastreamento`
   (no projeto Firebase `fleet-fbe10` ou em um projeto próprio);
2. baixar o novo `GoogleService-Info.plist` e substituir
   `ios/Runner/GoogleService-Info.plist` (o arquivo já está referenciado no
   projeto Xcode; basta sobrescrever e commitar);
3. enviar a chave APNs (.p8) em Firebase → Configurações do projeto →
   Cloud Messaging → configuração do app iOS;
4. se necessário, atualizar `lib/firebase_options.dart` com os dados iOS do
   novo app (hoje o Android usa `google-services.json` e está OK).

O restante do app (login, mapa, veículos, alertas) funciona no iOS normalmente.

---

## Versão do app

A versão vem de `pubspec.yaml`:

```yaml
version: 1.2.0+3
```

- `1.2.0` = `versionName` / CFBundleShortVersionString (visível ao usuário)
- `3` = `versionCode` / CFBundleVersion (precisa sempre aumentar em cada envio à
  Google Play ou App Store)

Para gerar uma nova versão, altere para algo como `1.2.1+4` e faça commit/push.
O `codemagic.yaml` usa a versão do `pubspec.yaml` automaticamente.

## Build local (opcional)

No repositório limpo, o keystore **não** está incluído. Para compilar localmente
no seu Linux, use as mesmas variáveis do Codemagic:

```bash
cd /home/jorge/Projetos/app_asolucao/asolucao-app
export PATH=/opt/flutter/bin:$PATH
export CM_KEYSTORE_PATH=/home/jorge/Projetos/app_asolucao/environment/asolucao-release.jks
export CM_KEYSTORE_PASSWORD=$(grep '^storePassword=' /home/jorge/Projetos/app_asolucao/environment/key.properties | cut -d= -f2-)
export CM_KEY_ALIAS=asolucao
export CM_KEY_PASSWORD=$(grep '^keyPassword=' /home/jorge/Projetos/app_asolucao/environment/key.properties | cut -d= -f2-)
flutter pub get
flutter test
flutter build apk --release
```

## Problemas comuns

- **Flutter 3.47.7 não encontrada no Codemagic:** troque `flutter: 3.47.7` por
  `flutter: stable` nos dois workflows do `codemagic.yaml`.
- **Falha de assinatura Android:** confirme que a referência do keystore no
  Codemagic é `asolucao_release`, o alias é `asolucao` e que as duas senhas
  coincidem com `key.properties`. Não commite o keystore.
- **Falha de assinatura iOS:** verifique se o App ID
  `com.asolucao.rastreamento` existe no Apple Developer com **Push
  Notifications** habilitado, se a chave de API tem papel **App Manager** e se
  `CERTIFICATE_PRIVATE_KEY` foi colada inteira (com cabeçalho/rodapé) no grupo
  `ios_signing`.
- **Cota do Codemagic:** builds iOS usam minutos de máquina macOS; acompanhe o
  consumo no painel. Para o Android, se tiver billing habilitado, use
  `instance_type: linux_x2`.
- **Mudar contatos/URLs do app:** edite `lib/config/app_config.dart` e faça
  commit. (O gerador white-label original continua na pasta
  `/home/jorge/Projetos/app_asolucao/traccar-manager/tools/whitelabel.py`.)
