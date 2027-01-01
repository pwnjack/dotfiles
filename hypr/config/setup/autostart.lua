return function()
    hl.on("hyprland.start", function()
        -- System UI components. respawn.sh restarts a daemon that crashes
        -- and leaves one that was stopped on purpose alone.
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh waybar")
        -- Notifications and the password prompt: Quickshell, or SwayNC and
        -- mate-polkit (options/quickshell-notifications)
        hl.exec_cmd("$HOME/.config/scripts/hyprland/notifications.sh run")

        -- Wallpaper management
        hl.exec_cmd("awww-daemon")
        hl.exec_cmd("$HOME/.config/scripts/hyprland/restore-wallpaper.sh")
        hl.exec_cmd("$HOME/.config/sddm/watch_wallpaper.sh")

        -- System services
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh hypridle")
        hl.exec_cmd("$HOME/.config/scripts/hyprland/respawn.sh hyprsunset")
        hl.exec_cmd("wl-paste --type text --watch cliphist store")
        hl.exec_cmd("wl-paste --type image --watch cliphist store")

        -- The search bar and the workspace overview wait hidden, so Super+Space
        -- and a held Super+Tab open at once
        hl.exec_cmd("$HOME/.config/scripts/hyprland/resident.sh")

        -- User startup script
        hl.exec_cmd("$HOME/.config/scripts/hyprland/startup.sh")
    end)
end
