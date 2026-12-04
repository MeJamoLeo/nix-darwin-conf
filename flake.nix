{
  description = "Nix for macOS configuration";

  inputs = {
    nixpkgs-darwin.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # nixvim（他 flake-parts ベースの input）に「aarch64-darwin だけ」を反復させる
    # ためのシステム集合。nix-systems/default は全 4 systems を返し、その中の
    # x86_64-darwin は nixpkgs 26.11 でサポートが落ちたため、他の flake の per-system
    # 評価が throw する。全ホスト aarch64-darwin なので絞って安全。
    #   2026-10-23：x1nano（x86_64-linux）を足したので、nix-systems の固定リポジトリ
    #   ではなく repo 内の nix/systems（aarch64-darwin + x86_64-linux）を指す。
    systems = {
      url = "path:./nix/systems";
      flake = false;
    };

    # git だけ安定版にピン留めするための独立 nixpkgs。
    #   unstable の git 2.54.0 は「長い unicode ファイル名」を含む作業ツリーの
    #   untracked 走査（git status --untracked-files=all / git ls-files -o）で
    #   SIGTRAP（スタック保護が検知するバッファオーバーフロー）を起こすリグレッション。
    #   hunk・git-crypt も内部で untracked 走査を呼ぶため巻き添えで落ちる。
    #   nixos-25.05 の git 2.50.1 は無傷なので、modules/apps/git/home.nix の
    #   programs.git.package でこれを参照する。2.54.x で修正されたらこの input ごと外す。
    #   （follows を張らない＝git を古い版に固定するのが目的なので独立させる）
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-25.05";

    # claude-code だけを「常に最新」に保つための独立 nixpkgs（2026-10-02 新設）。
    #   nixpkgs の claude-code は update bot がほぼ毎日版を上げている
    #   （実測 2026-09〜10：1〜2日に1回 commit）。古くなる原因は上流ではなく
    #   **こちらの flake.lock が動かないこと**だったので、claude-code 用の input を
    #   独立させて rebuild のたびにこれだけ bump する
    #   （modules/apps/claude/home.nix の nh ラッパが実行）。
    #   ★ follows を張らない＝「更新サイクルを他と分離すること自体が目的」。
    #     nixpkgs-darwin 全体を自動 bump すると nvim/git まで巻き込み、意図して
    #     ピン留めしてきたもの（上の nixpkgs-stable の git 2.50.1 など）が壊れる。
    #   代償：flake.lock に nixpkgs が1本増える＋eval で2つ目の nixpkgs を
    #     instantiate する（claude-code が unfree なので legacyPackages ではなく
    #     config.allowUnfree 付きの import が必要。詳細は claude/home.nix）。
    nixpkgs-claude.url = "github:nixos/nixpkgs/nixpkgs-unstable";

    # home-manager, used for managing user configuration
    home-manager = {
      # `follows` で nixpkgs を親と揃え、依存バージョン差異による問題を避ける。
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    darwin = {
      url = "github:lnl7/nix-darwin";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    nixvim = {
      url = "github:nix-community/nixvim";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      # 上の `systems` input を follows。x86_64-darwin を含まないので、
      # nixpkgs 26.11 (drop 済み) と組み合わせても per-system 評価が throw しない。
      inputs.systems.follows = "systems";
    };

    neru = {
      url = "github:y3owk1n/neru";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # herdr: tmux ライクな “エージェント対応” ターミナルマルチプレクサ（Rust 単一バイナリ）。
    #   nixpkgs 未収録なので flake input として取り込み、overlay で pkgs.herdr を供給する
    #   （neru と同じ作法）。follows で nixpkgs を揃えて重複ビルド/eval コストを抑える。
    #   ★ v0.9.3 に固定している（2026-10-25）。0.9.4 以降は --remote の OS 判定が
    #     「PowerShell を先に試し、終了コードが非 0 なら Windows ではない」方式になり、
    #     終了コードを伝搬しない SSH サーバ（Tailscale SSH on macOS, tailscale#18256）が
    #     相手だと `remote command exited before producing its output marker` で落ちる。
    #     0.9.3 は POSIX を先に試すので終了コードを見ず、同じ相手でも通る（x1nano で A/B 実測）。
    #     解除の条件: herdr 側が marker 不在でも POSIX probe にフォールバックするようになる、
    #     または Tailscale が macOS の終了コード伝搬を直す。どちらかが入ったら pin を外す。
    herdr = {
      url = "github:ogulcancelik/herdr/v0.9.3";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # hunk: エージェント製 changeset をレビューするデスクトップ風ターミナル差分ビューア
    #   （github:modem-dev/hunk・Rust）。nixpkgs 未収録なので flake input で取り込む。
    #   overlay は無いので packages.<system>.hunk を specialArgs 経由で
    #   modules/apps/core-packages/home.nix が直接参照する（herdr と違い pkgs.* にはしない）。
    hunk = {
      url = "github:modem-dev/hunk";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      # hunk -> bun2nix は flake-parts + nix-systems/default を使う。x86_64-darwin
      # を含めるとドロップ後の nixpkgs 26.11 で per-system 評価が throw するので
      # 上の `systems`（aarch64-darwin 限定）に follows で差し替える。
      # nix 2.27 は `inputs.hunk.inputs.bun2nix.inputs.X` の3階層 override 時に
      # bun2nix を registry で解決しようとして `flake:bun2nix` を探し落ちるので、
      # URL を明示して registry lookup を回避する。
      inputs.bun2nix.url = "github:nix-community/bun2nix";
      inputs.bun2nix.inputs.systems.follows = "systems";
    };

    # zen-browser: Zen（Firefox フォーク）の home-manager モジュールを供給する
    #   コミュニティ flake（github:0xc000022070/zen-browser-flake）。
    #
    #   ★ なぜ homebrew cask ではなく flake input なのか（2026-08-27 に移行）：
    #     Zen の **Space / Folder / ピン留め** は prefs ではなく実行時ステート
    #     （プロファイル内の `zen-sessions.jsonlz4` ＝ LZ4 圧縮 JSON と places.sqlite の
    #     `zen_bookmarks_workspaces` テーブル）に入っている。素の `home.file` で user.js を
    #     置くやり方では **prefs までしか宣言できない**。この flake の HM モジュールは
    #     activation script で jsonlz4 を展開 → jq で書き換え → 再圧縮するので、Space と
    #     Folder を宣言的に固定できる。設定の実体は modules/apps/zen/home.nix。
    #
    #   ★ 副次的だが重要：モジュールが**プロファイルの場所を所有する**ので、
    #     youtube-gate が踏んでいた「プロファイル ID をハードコードして Zen 再作成時に
    #     黙って外れる」事故（modules/custom/youtube-gate/home.nix の旧コメント参照）が
    #     構造的に起きなくなる。
    #
    #   ★ darwin では `darwin.packageMode = "signed"` を使う（modules/apps/zen/home.nix）。
    #     upstream の .app 署名を保つので Team ID 依存の統合（1Password・iCloud
    #     Passwords・Touch ID・Gatekeeper）が壊れない。"wrapped" は .app 内に書き込んで
    #     署名を無効化するため採らない。
    #
    #   ⚠ Space / pin を宣言している間は **`darwin-rebuild switch` の前に Zen を終了**
    #     させること（activation script が zen-sessions.jsonlz4 に排他アクセスを要る）。
    zen-browser = {
      url = "github:0xc000022070/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
      inputs.home-manager.follows = "home-manager";
    };

    # firefox-addons: Firefox 系拡張（xpi）のパッケージ集。Zen の拡張を宣言的に
    #   固定するために要る（modules/apps/zen/home.nix の extensions）。
    #
    #   ★ nixpkgs には Firefox 拡張のパッケージ集が存在しない（`firefox-addons` も
    #     `nur` も attr が無いことを実測で確認）。よって外から取るしかない。
    #
    #   ★ NUR 全体ではなく rycee の addon サブディレクトリだけを指している。NUR は
    #     審査の無いコミュニティ meta リポジトリなので、全体を input にすると無関係な
    #     他人のリポジトリまで評価対象に入る。`?dir=` で必要な1ディレクトリに絞る。
    #
    #   ★ rycee = Robert Helgesson。nixpkgs の lib.maintainers に登録された人物で
    #     （GPG fingerprint 付き）、home-manager の中核メンテナ（公式 Matrix ルームが
    #     #hm:rycee.net）。NixOS Discourse でもブログ記事でも、HM で拡張を宣言する
    #     方法として一貫してこれが案内されている＝主流の選択。
    #
    #   ★ 中身は AMO の URL + sha256 の生成リストでしかない（実測確認済み）。
    #     インストールされる xpi は AMO から手で落としたものとバイト同一で、
    #     ハッシュで固定される。バージョンは flake.lock が pin するので
    #     `nix flake update firefox-addons` を打たない限り動かない。
    #
    #   ⚠ nixpkgs の `fetchFirefoxAddon` を代わりに使ってはいけない。あれは xpi を
    #     解凍して manifest.json を書き換えて再 zip するので **AMO 署名が壊れ**、
    #     `xpinstall.signatures.required = false` が必要になる（＝プロファイル全体で
    #     未署名拡張を許可する羽目になる）。nixpkgs のドキュメントも「Nix で入れた
    #     addon は有効な署名を持たないので検証を無効化している」と明言している。
    #     rycee の xpi は無改変コピーなので署名が保たれ、Zen の packageMode="signed"
    #     とも噛み合う。
    firefox-addons = {
      url = "gitlab:rycee/nur-expressions?dir=pkgs/firefox-addons";
      inputs.nixpkgs.follows = "nixpkgs-darwin";
    };

    # hermes-agent: Nous Research の自律エージェント（永続メモリ＋自律スキル作成・MIT）。
    #   公式 flake は aarch64-darwin をビルド対象に含むが、出しているモジュールは
    #   nixosModules.default だけ。outputs を実測で列挙して確認済み（apps / checks /
    #   devShells / formatter / legacyPackages / nixosConfigurations / nixosModules /
    #   overlays / packages ＝ darwinModules も homeModules も存在しない）。公式 docs の
    #   getting-started/nix-setup も NixOS モジュールしか扱わず darwin の記述が無い。
    #   よって darwin 側の配線は modules/apps/hermes/home.nix が自前で持つ。
    #
    #   ★ nixpkgs を follows しないのは意図的。この flake は uv2nix + pyproject-nix で
    #   Python 依存を解決していて（自前 nixpkgs は nixos-unstable ピン）、nixpkgs を
    #   差し替えるとホイールのビルドが壊れやすい。nixpkgs-stable を独立させているのと
    #   同じ理由＝「follows を張らないこと自体が目的」。代償は flake.lock に nixpkgs が
    #   もう1本増える eval コスト。
    #
    #   ★ 公開バイナリキャッシュは無い（flake に nixConfig 無し）。実測で
    #   packages.aarch64-darwin.default は 1191 derivation のローカルビルド＋
    #   1.5GiB DL / 6.3GiB 展開。この重さのため profile ではなく
    #   hosts/ogasawara.nix にだけ配線している（理由はそのファイル）。
    hermes-agent.url = "github:NousResearch/hermes-agent";

    # ghostty-cursor-shaders: Ghostty 用の GLSL カーソルシェーダ集（trail / boom）。
    #   パッケージではなく素の .glsl ファイル群なので flake = false でソースツリーとして取り込み、
    #   modules/apps/ghostty/home.nix が custom-shader に store 絶対パスで参照する
    #   （~/.config/ghostty/shaders に生 clone しない＝宣言的に固定）。更新は nix flake update。
    ghostty-cursor-shaders = {
      url = "github:sahaj-b/ghostty-cursor-shaders";
      flake = false;
    };

    # ── NixOS 機（x1nano）用 ──────────────────────────────────────
    #   2026-10-23 に x1nano をこの flake の4台目として新設計した（旧 nixos-cp の吸収）。
    #   OS は nixos-unstable：mac 側（nixpkgs-unstable）と同じ版の線に乗せ、共有の
    #   home モジュール（modules/apps/*/home.nix）が両 OS で同じ版の home-manager /
    #   nixvim で評価されるようにする。home-manager・nixvim・herdr・zen-browser 等は
    #   mac と同じ input を使い回す（NixOS 専用に増やすのは下の4本だけ）。
    nixpkgs-nixos.url = "github:nixos/nixpkgs/nixos-unstable";

    # niri-flake は設定面（programs.niri.settings）と `niri validate` だけ使う。
    # niri 本体は nixpkgs の programs.niri から。
    niri = {
      url = "github:sodiboo/niri-flake";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    # DankMaterialShell（niri 上のバー・ランチャ等）。HM モジュールが settings を
    # 宣言的に持てるので nixpkgs の programs.dms-shell ではなくこちら。
    dms = {
      url = "github:AvengeMedia/DankMaterialShell/stable";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    # The greeter left the DMS flake for its own repo, so `dms` alone no longer provides it.
    dms-greeter = {
      url = "github:duxlabs-dev/dux-greeter";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    # wayvibes: Wayland でキー打鍵音を鳴らす（soundpack は flake のソースツリー内）。
    wayvibes = {
      url = "github:sahaj-b/wayvibes";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
    };

    # hazkey: fcitx5 Japanese IME with live conversion (azooKey engine + Zenzai).
    # Not in nixpkgs; this flake ships the packages and the NixOS module.
    nix-hazkey = {
      url = "github:aster-void/nix-hazkey";
      inputs.nixpkgs.follows = "nixpkgs-nixos";
      inputs.home-manager.follows = "home-manager";
    };
  };

  ##################################################################################
  #
  #  構造の地図（詳細ルールは各ディレクトリの中身が自己記述する）：
  #
  #    hosts/<name>.nix       機体 = 1台1ファイル。profile を import し差分だけ書く
  #    profiles/<role>.nix    役割 = トピックの束（システム層 + ユーザー層の配線）
  #    modules/<kind>/<topic>/  1 関心事 = 1 ディレクトリ。<kind> は種別バケツ：
  #                             base   = この機体の土台インフラ
  #                             apps   = 既製品 + 設定値
  #                             custom = 自作システム
  #                             domain = 生活ドメイン（“なぜあるか”が主）
  #                           ファイル名が適用層を宣言：
  #                             darwin.nix = nix-darwin 層 / home.nix = home-manager 層
  #                             （将来 NixOS を足すなら nixos.nix を同居させる）
  #                           置き場所ルールの全文は modules/CLAUDE.md
  #    modules/_archive/      退役トピック。復帰は profile に import 1行
  #    keys.nix               デバイス公開鍵台帳（◆外部公開、下の sshKeys）
  #
  ##################################################################################
  outputs = inputs @ {
    self,
    nixpkgs-darwin,
    darwin,
    home-manager,
    ...
  }: let
    username = "treo";
    system = "aarch64-darwin";

    mkDarwinConfig = hostname: let
      specialArgs =
        inputs
        // {
          inherit username hostname;
        };
    in
      darwin.lib.darwinSystem {
        inherit system specialArgs;
        modules = [
          {
            nixpkgs.overlays = [
              inputs.neru.overlays.default
              inputs.herdr.overlays.default
              # ★ packages.<system> ではなく overlay を使う。前者は rycee の flake が
              #   **自前の nixpkgs インスタンス**を立てるので、こちらの
              #   nixpkgs.config.allowUnfree（modules/base/nix-core/darwin.nix）が届かず、
              #   unfree ライセンスの拡張（Unhook = unhook-eula）が評価を拒否される。
              #   overlay ならこちらの pkgs で組まれるので config が効く。
              inputs.firefox-addons.overlays.default
            ];
          }

          # 機体ファイル（profile の import と機体固有差分はこの中）
          ./hosts/${hostname}.nix

          # home-manager の土台配線。ユーザーのモジュール選択は profile 側が行う
          home-manager.darwinModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            # HM が新たに管理し始めたファイル（例: ~/.zprofile）と既存の
            # 管理外ファイルが衝突したとき、エラーで止めず .hm-backup に退避する
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs = specialArgs;
          }
        ];
      };

    # NixOS 機。hosts/<name>.nix → profiles/nixos-laptop.nix → modules/*/nixos.nix・home.nix
    # の組み立ては mac と同じ。違うのは OS の土台（nixosSystem）と home ディレクトリだけ。
    mkNixosConfig = hostname: system: let
      specialArgs =
        inputs
        // {
          inherit username hostname;
        };
    in
      inputs.nixpkgs-nixos.lib.nixosSystem {
        inherit system specialArgs;
        modules = [
          {
            nixpkgs.overlays = [
              inputs.herdr.overlays.default
              inputs.firefox-addons.overlays.default
            ];
          }
          ./hosts/${hostname}.nix
          home-manager.nixosModules.home-manager
          {
            home-manager.useGlobalPkgs = true;
            home-manager.useUserPackages = true;
            home-manager.backupFileExtension = "hm-backup";
            home-manager.extraSpecialArgs = specialArgs;
          }
        ];
      };
  in {
    nixosConfigurations = {
      x1nano = mkNixosConfig "x1nano" "x86_64-linux"; # ThinkPad X1 Nano
    };

    darwinConfigurations = {
      ogasawara = mkDarwinConfig "ogasawara"; # Mac mini M4
      tanegashima = mkDarwinConfig "tanegashima"; # MacBook Air M1
      dejima = mkDarwinConfig "dejima"; # 使い捨て VM (sandbox)
    };

    # ◆ 外部公開 output（他リポジトリとの契約。パスを動かしても output 名は変えない）

    # 全マシンで共有する home-manager モジュール（単一源）。
    # mac 3台は profiles/mac-workstation.nix 経由で取り込み済み。
    # NixOS(nixos-cp) はこの flake を input にして homeModules.tmux を import する。
    # system 非依存（純粋な module 関数）なので Linux/Darwin 双方で評価できる。
    homeModules.tmux = import ./modules/apps/tmux/home.nix;

    # ~/Forge 規約（旧 ~/Box の後継）。全機で単一の作業 repo 置き場を共有する。
    # mac 3台は profiles/mac-workstation.nix 経由。NixOS(x1nano) はこの output を
    # input.nix-darwin-conf.homeModules.forge として import する（tmux と同パターン）。
    homeModules.forge = import ./modules/base/forge/home.nix;

    # Claude Code の managed settings（秘密読み出し禁止 hook。JSON 単一源は
    # modules/apps/claude/managed-settings.nix）。mac 3台は profiles/
    # mac-workstation.nix の darwin.nix 経由。NixOS はこの output を
    # **configuration（システム層）の imports** に足す（homeModules と違い
    # home-manager 側ではない点に注意。/etc/claude-code/ に root 所有で置く）。
    nixosModules.claude-managed-settings = import ./modules/apps/claude/nixos.nix;

    # デバイス公開鍵台帳（単一源）。詳細は keys.nix のコメント参照。
    # NixOS(x1nano) からは inputs.nix-darwin-conf.sshKeys.<device> で参照して
    # authorizedKeys に選択する（homeModules.tmux と同じ共有パターン）。
    sshKeys = import ./keys.nix;

    # nix code formatter。system 側と同じ nixpkgs-darwin から引く（`nixpkgs` を
    # 未宣言のまま参照すると registry 解決の indirect input が lock に生えるため）。
    formatter.${system} = nixpkgs-darwin.legacyPackages.${system}.alejandra;
  };
}
