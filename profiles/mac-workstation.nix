{
  username,
  nixvim,
  zen-browser,
  ...
}: {
  ##########################################################################
  #
  #  mac-workstation — 「私の作業用 mac」という役割のセットメニュー。
  #
  #  ogasawara / tanegashima がそのまま共有し、dejima は hosts/dejima.nix で
  #  引き算する。機体固有の差分はここに書かず hosts/<name>.nix へ。
  #
  #  モジュールの実体は modules/<kind>/<topic>/ に居る（<kind> = base/apps/custom/
  #  domain の種別バケツ。1 関心事 = 1 ディレクトリ、darwin.nix = システム層 /
  #  home.nix = ユーザー層）。置き場所ルールは modules/CLAUDE.md。
  #
  ##########################################################################

  # ── システム層（nix-darwin）─────────────────────────────
  imports = [
    ../modules/base/nix-core/darwin.nix
    ../modules/base/macos-defaults/darwin.nix
    ../modules/base/homebrew-base/darwin.nix
    ../modules/base/host-users/darwin.nix
    ../modules/base/remote-access/darwin.nix
    ../modules/base/firewall/darwin.nix
    ../modules/apps/karabiner/darwin.nix # cask。ルールは下の apps/karabiner/home.nix
    ../modules/custom/network-block/darwin.nix
    ../modules/custom/youtube-gate/darwin.nix
    ../modules/domain/latex/darwin.nix
    ../modules/domain/school/txst/darwin.nix
    ../modules/apps/claude/darwin.nix # managed settings（秘密読み出し禁止 hook。エージェント自身に外させない層）
  ];

  # Off, not removed: the off state runs the cleanup (system PAC, Zen prefs.js) that a plain
  # un-import would skip. Re-enable by deleting this line.
  my.youtubeGate.enable = false;

  # ── ユーザー層（home-manager）───────────────────────────
  home-manager.users.${username} = {
    imports = [
      # base — 機体の土台規約
      ../modules/base/forge/home.nix # ◆ homeModules.forge として外部公開中
      ../modules/base/remote-access/home.nix # 機体どうしの ssh（ogasawara は 2222）
      # apps — 既製品 + 設定値
      ../modules/apps/shell/home.nix
      ../modules/apps/core-packages/home.nix
      ../modules/apps/git/home.nix
      ../modules/apps/tmux/home.nix # ◆ homeModules.tmux として外部公開中
      ../modules/apps/nixvim/home.nix
      ../modules/apps/starship/home.nix
      ../modules/apps/ghostty/home.nix
      ../modules/apps/zed/home.nix
      ../modules/apps/herdr/home.nix
      ../modules/apps/claude/home.nix
      ../modules/apps/claude/plugins.nix # プラグインの宣言（settings.json には触れない）
      ../modules/apps/bitwarden/home.nix # fleet 横断の秘密ストア(D1)の CLI = rbw
      # WM は OmniWM（2026-08-30 に AeroSpace から移行、2026-09-09 に AeroSpace を退役）。
      # 戻すなら modules/_archive/README.md の aerospace 節を参照。
      ../modules/apps/omniwm/home.nix # 設定は omniwm/settings.nix が正本（UUID 層だけ実機の GUI が正）
      ../modules/apps/handy/home.nix
      ../modules/apps/karabiner/home.nix # ~/.config/karabiner/karabiner.json
      ../modules/apps/file-defaults/home.nix # IINA/sioyek/Zed 関連付け + noTunes
      ../modules/apps/sioyek/home.nix # 既定の PDF ビューア（x1nano と共通）
      ../modules/apps/zen/home.nix # 既定ブラウザ。Space/Folder を宣言的に固定する
      ../modules/apps/mpv/home.nix # mpv + yt-dlp（YouTube を音だけ流す）
      ../modules/custom/fm/home.nix # fm：mpv を操作する香水瓶風 TUI（claudefm / skfm）
      ../modules/custom/app-pad/home.nix # Option+数字 でアプリを OmniWM の scratchpad として出し入れ

      # custom — 自作システム
      ../modules/custom/chrome-anjin/home.nix
      ../modules/custom/earbud-ptt/home.nix # EarPods のリモコンで Handy を操作（apps/karabiner・apps/handy のオプションに依存）
      ../modules/custom/discord/home.nix # discord-api: Bitwarden の bot token で REST を叩く
      ../modules/custom/youtube-gate/home.nix
      ../modules/custom/cp/tools/home.nix
      ../modules/custom/cp/dashboard/home.nix
      ../modules/custom/calendar-dashboard/home.nix
      ../modules/custom/record-blocks/home.nix # 日次で前日の作業ブロックを transcript から復元
      # domain — 生活ドメイン
      ../modules/domain/latex/home.nix
      ../modules/domain/school/txst/home.nix
      ../modules/domain/school/cs4355/home.nix # Fall 2026 限定。学期末に _archive/ へ
      # 外部 flake 供給の HM モジュール
      ((nixvim.homeModules or nixvim.homeManagerModules).nixvim)
      zen-browser.homeModules.default # 設定値は ../modules/apps/zen/home.nix 側
    ];

    home = {
      username = username;
      homeDirectory = "/Users/${username}";

      # Home Manager release compatibility。HM 本体の更新でこの値を変える必要はない。
      stateVersion = "24.05";
    };

    # Let Home Manager install and manage itself.
    programs.home-manager.enable = true;
  };
}
