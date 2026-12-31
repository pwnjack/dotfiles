return function()
    hl.on("hyprland.start", function()
        -- System UI components. respawn.sh restarts a daemon that crashes
        -- and leaves one that was stopped on purpose alone.
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh waybar")
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh swaync")

        -- Wallpaper management
        hl.exec_cmd("awww-daemon")
        hl.exec_cmd("$HOME/.config/scripts/hyprland/restore-wallpaper.sh")
        hl.exec_cmd("$HOME/.config/sddm/watch_wallpaper.sh")

        -- System services
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh hypridle")
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh hyprsunset")
        -- Polkit agent: mate-polkit ships no PATH executable or user unit; its GTK3
        -- dialog takes the matugen GTK theme at a third of hyprpolkitagent's memory.
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh /usr/lib/mate-polkit/polkit-mate-authentication-agent-1")
        hl.exec_cmd("wl-paste --type text --watch cliphist store")
        hl.exec_cmd("wl-paste --type image --watch cliphist store")

        -- The search bar and the workspace overview wait hidden, so Super+Space
        -- and a held Super+Tab open at once
        hl.exec_cmd("$HOME/.config/scripts/hyprland/resident.sh")

        -- User startup script
        hl.exec_cmd("$HOME/.config/scripts/hyprland/startup.sh")
    end)
end
