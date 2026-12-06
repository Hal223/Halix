# Sway config, installed as /etc/sway/config and passed via --config (no home-manager, no stow).
# ~/.config/sway/config is ignored; edit this file and rebuild instead.
# Nix interpolations (${...}) pin every tool to a store path.
{
  pkgs,
  outputs ? "",
  ...
}: let
  ipc = "noctalia msg";
  wpctl = "${pkgs.wireplumber}/bin/wpctl";
  brightnessctl = "${pkgs.brightnessctl}/bin/brightnessctl";
  grim = "${pkgs.grim}/bin/grim";
  slurp = "${pkgs.slurp}/bin/slurp";
  wl-copy = "${pkgs.wl-clipboard}/bin/wl-copy";
  nwg-displays = "${pkgs.nwg-displays}/bin/nwg-displays";
in ''
  ### Variables
  # Logo key. Use Mod1 for Alt.
  set $mod Mod4
  # Home row direction keys, like vim
  set $left h
  set $down j
  set $up k
  set $right l
  # Your preferred terminal emulator
  set $term ${pkgs.ghostty}/bin/ghostty
  # Application launcher (Noctalia's built-in one replaces wofi)
  set $menu ${ipc} panel-toggle launcher

  ### Outputs (generated from hal.outputs)
  ${outputs}

  # Ad-hoc monitor layout from nwg-displays ($mod+p), saved to
  # ~/.config/sway/outputs. Included after the Nix outputs so it wins.
  # (The glob keeps sway quiet before the first save.)
  include ~/.config/sway/outputs*

  ### Colors: window borders from Noctalia's theme (written by its
  # sway-borders template; the glob keeps sway quiet before the first run)
  include ~/.config/sway/noctalia*

  ### Window decorations: no title bars, just a thin colored border.
  # (Tabbed/stacked layouts still show titles, since they need them for the tabs.)
  default_border pixel 2
  default_floating_border pixel 2

  ### Input
  input type:keyboard {
      xkb_numlock enabled
  }

  # Touchpad: natural (reversed) scrolling. Mice are left alone.
  input type:touchpad {
      natural_scroll enabled
  }

  ### Shell: bar, notifications, launcher, control center, wallpaper
  exec noctalia

  ### Key bindings
  # Start a terminal
  bindsym $mod+Return exec $term

  # Kill focused window
  bindsym $mod+q kill

  # Start your launcher
  bindsym $mod+d exec $menu

  # Noctalia panels
  bindsym $mod+x exec ${ipc} panel-toggle control-center
  bindsym $mod+comma exec ${ipc} settings-toggle

  # Drag floating windows with $mod + left mouse; resize with $mod + right mouse.
  floating_modifier $mod normal

  # Reload the sway and Noctalia configs
  bindsym $mod+Shift+c reload; exec ${ipc} config-reload

  # Exit sway (logs you out of your Wayland session)
  bindsym $mod+Shift+e exec swaynag -t warning -m 'You pressed the exit shortcut. Do you really want to exit sway? This will end your Wayland session.' -B 'Yes, exit sway' 'swaymsg exit'

  ### Moving around
  # Move your focus around
  bindsym $mod+$left focus left
  bindsym $mod+$down focus down
  bindsym $mod+$up focus up
  bindsym $mod+$right focus right
  bindsym $mod+Left focus left
  bindsym $mod+Down focus down
  bindsym $mod+Up focus up
  bindsym $mod+Right focus right

  # Move the focused window with the same, but add Shift
  bindsym $mod+Shift+$left move left
  bindsym $mod+Shift+$down move down
  bindsym $mod+Shift+$up move up
  bindsym $mod+Shift+$right move right
  bindsym $mod+Shift+Left move left
  bindsym $mod+Shift+Down move down
  bindsym $mod+Shift+Up move up
  bindsym $mod+Shift+Right move right

  ### Workspaces
  bindsym $mod+1 workspace number 1
  bindsym $mod+2 workspace number 2
  bindsym $mod+3 workspace number 3
  bindsym $mod+4 workspace number 4
  bindsym $mod+5 workspace number 5
  bindsym $mod+6 workspace number 6
  bindsym $mod+7 workspace number 7
  bindsym $mod+8 workspace number 8
  bindsym $mod+9 workspace number 9
  bindsym $mod+0 workspace number 10
  bindsym $mod+Shift+1 move container to workspace number 1, workspace number 1
  bindsym $mod+Shift+2 move container to workspace number 2, workspace number 2
  bindsym $mod+Shift+3 move container to workspace number 3, workspace number 3
  bindsym $mod+Shift+4 move container to workspace number 4, workspace number 4
  bindsym $mod+Shift+5 move container to workspace number 5, workspace number 5
  bindsym $mod+Shift+6 move container to workspace number 6, workspace number 6
  bindsym $mod+Shift+7 move container to workspace number 7, workspace number 7
  bindsym $mod+Shift+8 move container to workspace number 8, workspace number 8
  bindsym $mod+Shift+9 move container to workspace number 9, workspace number 9
  bindsym $mod+Shift+0 move container to workspace number 10, workspace number 10

  # Move the current workspace (and its windows) to another monitor
  bindsym $mod+Ctrl+$left  move workspace to output left
  bindsym $mod+Ctrl+$down  move workspace to output down
  bindsym $mod+Ctrl+$up    move workspace to output up
  bindsym $mod+Ctrl+$right move workspace to output right
  bindsym $mod+Ctrl+Left   move workspace to output left
  bindsym $mod+Ctrl+Down   move workspace to output down
  bindsym $mod+Ctrl+Up     move workspace to output up
  bindsym $mod+Ctrl+Right  move workspace to output right

  ### Monitors: arrange, resize and position screens live (GUI)
  bindsym $mod+p exec ${nwg-displays}
  for_window [app_id="nwg-displays"] floating enable

  ### Layout
  bindsym $mod+b splith
  bindsym $mod+v splitv

  # Switch the current container between different layout styles
  #bindsym $mod+s layout stacking
  #bindsym $mod+w layout tabbed
  #bindsym $mod+e layout toggle split

  # Make the current focus fullscreen
  bindsym $mod+f fullscreen

  # Toggle the current focus between tiling and floating mode
  bindsym $mod+Shift+space floating toggle

  # Swap focus between the tiling area and the floating area
  bindsym $mod+space focus mode_toggle

  # Move focus to the parent container
  bindsym $mod+a focus parent

  ### Scratchpad
  bindsym $mod+Shift+minus move scratchpad
  bindsym $mod+minus scratchpad show

  ### Resizing
  mode "resize" {
      bindsym $left resize shrink width 10px
      bindsym $down resize grow height 10px
      bindsym $up resize shrink height 10px
      bindsym $right resize grow width 10px
      bindsym Left resize shrink width 10px
      bindsym Down resize grow height 10px
      bindsym Up resize shrink height 10px
      bindsym Right resize grow width 10px
      bindsym Return mode "default"
      bindsym Escape mode "default"
  }
  bindsym $mod+r mode "resize"

  # Resize directly with $mod+Alt (from the old config)
  bindsym $mod+Mod1+Left  resize shrink width 10px
  bindsym $mod+Mod1+Down  resize grow height 10px
  bindsym $mod+Mod1+Up    resize shrink height 10px
  bindsym $mod+Mod1+Right resize grow width 10px
  bindsym $mod+Mod1+$left  resize shrink width 10px
  bindsym $mod+Mod1+$down  resize grow height 10px
  bindsym $mod+Mod1+$up    resize shrink height 10px
  bindsym $mod+Mod1+$right resize grow width 10px

  ### Screenshots (to clipboard)
  bindsym Print exec ${grim} - | ${wl-copy}
  bindsym $mod+Shift+s exec ${grim} -g "$(${slurp})" - | ${wl-copy}

  ### Media and brightness keys (work on the lock screen too)
  bindsym --locked XF86AudioRaiseVolume exec ${wpctl} set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+
  bindsym --locked XF86AudioLowerVolume exec ${wpctl} set-volume @DEFAULT_AUDIO_SINK@ 5%-
  bindsym --locked XF86AudioMute exec ${wpctl} set-mute @DEFAULT_AUDIO_SINK@ toggle
  bindsym --locked XF86AudioMicMute exec ${wpctl} set-mute @DEFAULT_AUDIO_SOURCE@ toggle
  bindsym --locked XF86MonBrightnessUp exec ${brightnessctl} set 5%+
  bindsym --locked XF86MonBrightnessDown exec ${brightnessctl} set 5%-

  # NixOS drop-ins (D-Bus/systemd environment import for portals, etc.)
  include /etc/sway/config.d/*
''
