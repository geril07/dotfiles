#!/bin/bash



# Source folder (where the original folders exist)
source_folder="${PWD}/.config"

# Destination folder (where symlinks will be created)
destination_folder="${HOME}/.config"

# Check if both folders exist
if [ ! -d "$source_folder" ]; then
    echo "Source folder doesn't exist."
    exit 1
fi

if [ ! -d "$destination_folder" ]; then
    echo "Destination folder doesn't exist."
    exit 1
fi

# Loop through each folder in the source folder
for folder in "$source_folder"/*; do
    if [ -d "$folder" ]; then
        # Get the folder name
        folder_name=$(basename "$folder")

        # Check if the symlink already exists in the destination folder
        if [ -e "$destination_folder/$folder_name" ]; then
            echo "Symlink for '$folder_name' already exists in destination folder."
        else
            # Create symlink
            ln -s "$folder" "$destination_folder/$folder_name"
            echo "Symlink created for '$folder_name'."
        fi
    fi
done

# Pi keeps its global extensions and settings under ~/.pi/agent. Link the
# tracked tree when the user does not already have a Pi configuration.
pi_source="$PWD/home/.pi"
pi_destination="$HOME/.pi"
if [ -d "$pi_source" ]; then
    if [ -e "$pi_destination" ] || [ -L "$pi_destination" ]; then
        echo "Symlink for '.pi' already exists in destination home."
    else
        ln -s "$pi_source" "$pi_destination"
        echo "Symlink created for '.pi'."
    fi
fi

# T3 keeps mutable app state under ~/.t3. Track only its portable config files.
t3_userdata_source="$PWD/home/.t3/userdata"
t3_userdata_destination="$HOME/.t3/userdata"
if [ -d "$t3_userdata_source" ]; then
    mkdir -p "$t3_userdata_destination"
    for item in settings.json keybindings.json client-settings.json; do
        source_path="$t3_userdata_source/$item"
        destination_path="$t3_userdata_destination/$item"
        [ -f "$source_path" ] || continue
        if [ -L "$destination_path" ]; then
            echo "T3 '$item' path is already a symlink."
        elif [ -e "$destination_path" ]; then
            echo "T3 '$item' already exists; back it up and link manually."
        else
            ln -s "$source_path" "$destination_path"
            echo "Symlink created for T3 '$item'."
        fi
    done
    # T3 refuses individual symlinked theme files, so link the whole directory.
    t3_themes_source="$t3_userdata_source/themes"
    t3_themes_destination="$t3_userdata_destination/themes"
    if [ -d "$t3_themes_source" ] && [ ! -L "$t3_themes_destination" ]; then
        if [ -d "$t3_themes_destination" ]; then
            rmdir "$t3_themes_destination" 2>/dev/null || echo "T3 'themes' directory is not empty; link it manually."
        fi
        if [ ! -e "$t3_themes_destination" ]; then
            ln -s "$t3_themes_source" "$t3_themes_destination"
            echo "Symlink created for T3 'themes'."
        fi
    fi
fi

# Antigravity (agy) reads global customizations from ~/.gemini/config. Link the
# tracked files so instructions, agents, skills and MCP servers stay shared.
agy_config_source="$PWD/home/.gemini/config"
agy_config_destination="$HOME/.gemini/config"
if [ -d "$agy_config_source" ]; then
    mkdir -p "$agy_config_destination"
    for item in AGENTS.md mcp_config.json skills; do
        source_path="$agy_config_source/$item"
        destination_path="$agy_config_destination/$item"
        [ -e "$source_path" ] || continue
        if [ -L "$destination_path" ]; then
            echo "Symlink for '$item' already exists in ~/.gemini/config."
        elif [ -d "$destination_path" ]; then
            if [ -z "$(ls -A "$destination_path")" ]; then
                rmdir "$destination_path"
                ln -s "$source_path" "$destination_path"
                echo "Symlink created for '$item' in ~/.gemini/config."
            else
                echo "'$item' directory is not empty; link it manually."
            fi
        elif [ -e "$destination_path" ]; then
            if cmp -s "$source_path" "$destination_path"; then
                rm "$destination_path"
                ln -s "$source_path" "$destination_path"
                echo "Symlink created for '$item' in ~/.gemini/config."
            else
                echo "'$item' differs; back it up and link manually."
            fi
        else
            ln -s "$source_path" "$destination_path"
            echo "Symlink created for '$item' in ~/.gemini/config."
        fi
    done
fi

# capped-bin holds the agent shell entry point and the Playwright shim. Link
# each file so the tracked tree stays the source of truth.
capped_bin_source="$PWD/home/.local/capped-bin"
capped_bin_destination="$HOME/.local/capped-bin"
if [ -d "$capped_bin_source" ]; then
    mkdir -p "$capped_bin_destination"
    for item in "$capped_bin_source"/*; do
        [ -e "$item" ] || continue
        name=$(basename "$item")
        destination="$capped_bin_destination/$name"
        if [ -L "$destination" ]; then
            ln -sfn "$item" "$destination"
        elif [ -e "$destination" ]; then
            echo "'$name' already exists and is not a symlink; skipping."
        else
            ln -s "$item" "$destination"
        fi
    done
fi

# Desktop entries tracked in home/.local/share/applications. Link each file so
# local overrides stay in the repo; generated entries stay local.
desktop_source="$PWD/home/.local/share/applications"
desktop_destination="$HOME/.local/share/applications"
if [ -d "$desktop_source" ]; then
    mkdir -p "$desktop_destination"
    for item in "$desktop_source"/*.desktop; do
        [ -e "$item" ] || continue
        name=$(basename "$item")
        destination="$desktop_destination/$name"
        if [ -L "$destination" ]; then
            ln -sfn "$item" "$destination"
        elif [ -e "$destination" ]; then
            echo "'$name' already exists and is not a symlink; skipping."
        else
            ln -s "$item" "$destination"
        fi
    done
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$desktop_destination" >/dev/null 2>&1 || true
    fi
fi

# capped owns its systemd slice. Ask the tool to install itself so the unit
# definition stays in capped.zsh; setup.sh only calls the public command.
capped_module="$HOME/.config/zsh/capped.zsh"
if command -v systemctl >/dev/null 2>&1 && command -v zsh >/dev/null 2>&1 && [ -r "$capped_module" ]; then
    if zsh -c 'source "$1" && capped install' _ "$capped_module"; then
        echo "Installed capped systemd slice."
    else
        echo "Failed to install capped systemd slice."
    fi
else
    echo "Skipping capped systemd slice install."
fi
